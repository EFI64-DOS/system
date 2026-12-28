// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
// Native process scanner shared by the EFI64-DOS ps, top and killall ports.
#include "common.h"
#include "os_api.h"
#include <time.h>
#include <strings.h>

enum { HZ=250, SLOTS=64 };
typedef struct {
    int pid, parent, group, tty;
    char state, name[64], args[513];
    unsigned kb, tenths;
    uint64_t ticks, start;
} Task;
static Task tasks[SLOTS];

static int fetch(char *buf,size_t cap,int pid,const char *file) {
    char path[64];
    if (pid) snprintf(path,sizeof path,"/proc/%d/%s",pid,file);
    else snprintf(path,sizeof path,"/proc/%s",file);
    int fd=open(path,O_RDONLY);
    if (fd<0) return -1;
    int n=read(fd,buf,cap-1);
    close(fd);
    if (n>=0) buf[n]=0;
    return n;
}

static int parse(Task *t,int pid) {
    char buf[512];
    if (fetch(buf,sizeof buf,pid,"stat")<=0) return 0;
    char *name=strchr(buf,'('), *end=strrchr(buf,')');
    if (!name || !end || end<=name || end-name>64 || end[1]!=' ' || !end[2]) return 0;
    *end=0;
    *t=(Task){.pid=pid,.state=end[2]};
    strcpy(t->name,name+1);
    char *s=end+3;
    for (int field=4;field<=23;field++) {
        char *next;
        uint64_t value=strtoull(s,&next,10);
        if (next==s) return 0;
        s=next;
        switch (field) {
        case 4: t->parent=value; break;
        case 5: t->group=value; break;
        case 7: t->tty=value&255; break;
        case 14: t->ticks=value; break;
        case 22: t->start=value; break;
        case 23: t->kb=value/1024; break;
        }
    }
    return 1;
}

static int scan(int arguments) {
    int count,n=0;
    char *paths=names("/proc",&count);
    if (!paths) die("/proc");
    for (int i=0;i<count && n<SLOTS;i++) {
        int pid=atoi(paths+i*256);
        if (!pid || !parse(tasks+n,pid)) continue; // May exit during enumeration.
        Task *t=tasks+n++;
        if (arguments) {
            if (t->state=='Z') {
                snprintf(t->args,sizeof t->args,"[%s] <defunct>",t->name);
                continue;
            }
            int bytes=fetch(t->args,sizeof t->args,pid,"cmdline");
            for (int j=0;j<bytes-1;j++)
                if ((unsigned char)t->args[j]<32 || t->args[j]==127) t->args[j]=' ';
        }
    }
    free(paths);
    return n;
}

static void normalize(const char *arg,char out[64]) {
    size_t len=strlen(arg);
    if (len>4 && !strcasecmp(arg+len-4,".exe")) len-=4;
    if (!len || len>=64) usage();
    memcpy(out,arg,len);
    out[len]=0;
}

pid_t *find_pid_by_name(const char *arg) {
    char name[64];
    normalize(arg,name);
    int count=scan(0),n=0;
    pid_t *pids=allocate((count+1)*sizeof *pids);
    for (int i=0;i<count;i++)
        if (tasks[i].pid!=getpid() && tasks[i].state!='Z' && !strcasecmp(tasks[i].name,name))
            pids[n++]=tasks[i].pid;
    pids[n]=0;
    return pids;
}

int edos_kill_named(pid_t pid,int sig,const char *arg) {
    char name[64];
    normalize(arg,name);
    int rc=efi64dos_syscall(SYS_KILL_NAMED,pid,sig,(uintptr_t)name);
    if (rc<0) errno=efi64dos_syscall(SYS_ERROR,0,0,0);
    return rc;
}

static unsigned number(const char *s,unsigned limit) {
    char *end;
    if (!s || !isdigit((unsigned char)*s)) usage();
    unsigned long n=strtoul(s,&end,10);
    if (*end || n>limit) usage();
    return n;
}

int ps_main(int argc,char **argv) {
    int filter=0;
    for (int i=1;i<argc;i++) {
        if (!strcmp(argv[i],"-p")) {
            filter=number(argv[++i],INT_MAX);
            if (!filter) usage();
        } else if (argv[i][0]!='-' || !argv[i][1] ||
                   strspn(argv[i]+1,"Aefalw")!=strlen(argv[i]+1)) usage();
    }
    int n=scan(1),shown=0;
    puts("  PID  PPID  PGID TTY   S    KiB     TIME COMMAND");
    for (int i=0;i<n;i++) {
        Task *t=tasks+i;
        if (filter && t->pid!=filter) continue;
        unsigned sec=t->ticks/HZ;
        printf("%5d %5d %5d tty%-2d %c %6u %02u:%02u:%02u %s\n",
            t->pid,t->parent,t->group,t->tty,t->state,t->kb,sec/3600,sec/60%60,sec%60,
            t->args[0] ? t->args : t->name);
        shown++;
    }
    return !shown;
}

static int memorySort;
static int compare(const void *a,const void *b) {
    const Task *x=a,*y=b;
    if (!memorySort && x->tenths!=y->tenths) return x->tenths>y->tenths ? -1:1;
    if (x->kb!=y->kb) return x->kb>y->kb ? -1:1;
    return x->pid-y->pid;
}

static uint64_t millis(void) {
    struct timespec now;
    if (clock_gettime(CLOCK_MONOTONIC,&now)) die("clock");
    return (uint64_t)now.tv_sec*1000+now.tv_nsec/1000000;
}

static int key(void) {
    int flags=fcntl(0,F_GETFL);
    if (flags<0 || fcntl(0,F_SETFL,flags|O_NONBLOCK)<0) return -1;
    unsigned char ch;
    int n=read(0,&ch,1);
    fcntl(0,F_SETFL,flags);
    return n==1 ? ch : -1;
}

int top_main(int argc,char **argv) {
    int batch=!isatty(0) || !isatty(1),full=0;
    unsigned delay=3,limit=0;
    for (int i=1;i<argc;i++) {
        const char *s=argv[i];
        if (*s++!='-' || !*s) usage();
        while (*s) {
            char opt=*s++;
            if (opt=='b') batch=1;
            else if (opt=='m') memorySort=1;
            else if (opt=='c') full=1;
            else if (opt=='d' || opt=='n') {
                unsigned n=number(*s ? s : argv[++i],86400);
                if (opt=='n') limit=n;
                else delay=n;
                if (!n) usage();
                break;
            } else usage();
        }
    }
    static struct { int pid; uint64_t start,ticks; } prev[SLOTS];
    int count=scan(0);
    uint64_t then=millis();
    for (unsigned round=1;;round++) {
        for (int i=0;i<count;i++) {
            prev[i].pid=tasks[i].pid;
            prev[i].start=tasks[i].start;
            prev[i].ticks=tasks[i].ticks;
        }
        uint64_t until=then+(round==1 ? 200 : delay*1000);
        while (millis()<until) {
            struct timespec pause={0,50000000};
            nanosleep(&pause,NULL);
            if (!batch) {
                int ch=key();
                if (ch=='q' || ch=='Q') return 0;
                if (ch=='m' || ch=='M') memorySort=1;
                if (ch=='p' || ch=='P') memorySort=0;
                if (ch>=0) break;
            }
        }
        int old=count;
        count=scan(full);
        uint64_t now=millis(),elapsed=now-then;
        then=now;
        for (int i=0;i<count;i++) {
            Task *t=tasks+i;
            for (int j=0;j<old;j++)
                if (prev[j].pid==t->pid && prev[j].start==t->start && elapsed) {
                    uint64_t cpu=(t->ticks-prev[j].ticks)*1000000/(elapsed*HZ);
                    t->tenths=cpu>1000 ? 1000 : cpu;
                    break;
                }
        }
        qsort(tasks,count,sizeof *tasks,compare);
        if (!batch) printf("\033[2J\033[H");
        printf("Up %us   %d processes   Sort: %s%s\n",(unsigned)(now/1000),count,
            memorySort ? "memory":"CPU",batch ? "" : "   M memory  P CPU  Q quit");
        char mem[128],load[96];
        if (fetch(mem,sizeof mem,0,"meminfo")>0 && fetch(load,sizeof load,0,"loadavg")>0) {
            char *line=strchr(mem,'\n');
            if (line) *line=' ';
            mem[strcspn(mem,"\n")]=0;
            load[strcspn(load,"\n")]=0;
            printf("%s   Load: %s\n",mem,load);
        }
        puts("  PID  PPID TTY   S    KiB  CPU% COMMAND");
        for (int i=0;i<count && (batch || i<20);i++) {
            Task *t=tasks+i;
            printf("%5d %5d tty%-2d %c %6u %3u.%u %.44s\n",t->pid,t->parent,t->tty,
                t->state,t->kb,t->tenths/10,t->tenths%10,t->args[0] ? t->args : t->name);
        }
        if (limit==round) return 0;
    }
}

int main(int argc,char **argv) {
    if(!strcmp(TOOL,"ps"))return ps_main(argc,argv);
    if(!strcmp(TOOL,"top"))return top_main(argc,argv);
    if(!strcmp(TOOL,"uptime")) {
        char load[96];
        struct timespec now;
        if(fetch(load,sizeof load,0,"loadavg")<0 || clock_gettime(CLOCK_MONOTONIC,&now))die("uptime");
        long t=now.tv_sec;
        if(argc==2 && !strcmp(argv[1],"-s")) {
            time_t boot=time(NULL)-t;
            char date[32];
            if(!strftime(date,sizeof date,"%Y-%m-%d %H:%M:%S",localtime(&boot)))return 1;
            puts(date);
        } else printf("up %ld days, %ld:%02ld, load average: %s",t/86400,t/3600%24,t/60%60,load);
        return 0;
    }
    int sig=SIGTERM,i=1,rc=0;
    if(i<argc && argv[i][0]=='-') {
        const char *s=argv[i++]+1;
        if(!strncmp(s,"SIG",3))s+=3;
        sig=!strcmp(s,"KILL")?SIGKILL:!strcmp(s,"STOP")?SIGSTOP:
            !strcmp(s,"CONT")?SIGCONT:!strcmp(s,"TERM")?SIGTERM:
            !strcmp(s,"INT")?SIGINT:!strcmp(s,"HUP")?SIGHUP:number(s,NSIG-1);
    }
    if(i==argc)usage();
    for(;i<argc;i++) {
        pid_t *ids=find_pid_by_name(argv[i]);
        if(!*ids) {fprintf(stderr,"killall: %s: no matching process\n",argv[i]);rc=1;}
        for(int j=0;ids[j];j++)
            if(edos_kill_named(ids[j],sig,argv[i])) {perror(argv[i]);rc=1;}
        free(ids);
    }
    return rc;
}
