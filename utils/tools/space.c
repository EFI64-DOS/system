// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
#include "common.h"
#include "os_api.h"

// We use several of these temporary strings in the same printf.
const char *make_human_readable_str(uint64_t count,unsigned block,unsigned unit) {
    static char buffers[4][32];
    static unsigned index;
    char *out=buffers[index++%4];
    uint64_t bytes=count*block;
    if (unit) {
        uint64_t value=bytes/unit;
        if (!strcmp(TOOL,"du") && bytes%unit) ++value;
        snprintf(out,32,"%llu",(unsigned long long)value);
    } else {
        unsigned suffix=0;
        uint64_t scale=1;
        while (bytes/scale>=1024 && suffix<6) { scale*=1024; suffix++; }
        if (!suffix) snprintf(out,32,"%u",(unsigned)bytes);
        else {
            unsigned tenths=(bytes/scale)*10+((bytes%scale)*10+scale/2)/scale;
            snprintf(out,32,"%u.%u%c",tenths/10,tenths%10," KMGTPE"[suffix]);
        }
    }
    return out;
}

static int volume(unsigned drive,unsigned unit) {
    OsVolumeSpace space;
    if (efi64dos_syscall(SYS_VOLUME,drive,(uintptr_t)&space,0)<0) {
        errno=efi64dos_syscall(SYS_ERROR,0,0,0);
        return -1;
    }
    char mount[]="/mnt/D";
    mount[5]='A'+drive;
    uint64_t used=space.total_bytes-space.free_bytes;
    unsigned percent=space.total_bytes ? (unsigned)((used*100+space.total_bytes-1)/space.total_bytes) : 0;
    char label[] = {(char)('A'+drive), ':', 0};
    printf("%-10s %12s %12s %12s %3u%% %s\n",drive==OS_TMPFS_DEV ? "tmpfs" : label,
        make_human_readable_str(space.total_bytes,1,unit),
        make_human_readable_str(used,1,unit),
        make_human_readable_str(space.free_bytes,1,unit),
        percent,drive==OS_TMPFS_DEV ? "/tmp" : drive==2 ? "/" : mount);
    return 0;
}

// Native df queries mounted volumes directly. There is no Linux mount table.
int df_main(int argc,char **argv) {
    unsigned unit=1024;
    int i=1,rc=0;
    for (;i<argc && argv[i][0]=='-' && argv[i][1];i++) {
        if (!strcmp(argv[i],"--")) { i++; break; }
        for (const char *s=argv[i]+1;*s;s++) {
            if (*s=='h') unit=0;
            else if (*s=='k') unit=1024;
            else if (*s=='m') unit=1048576;
            else if (*s!='P' && *s!='a') usage();
        }
    }
    printf("Filesystem %12s %12s %12s Use%% Mounted on\n",
        unit==1024 ? "1K-blocks" : unit ? "1M-blocks" : "Size","Used","Available");
    if (i==argc) {
        for (unsigned d=2;d<26;d++) {
            if (!volume(d,unit)) continue;
            if (errno==ENODEV && d!=2) break;
            perror("df");
            rc=1;
        }
        if (volume(OS_TMPFS_DEV,unit) && errno!=ENODEV) {
            perror("/tmp");
            rc=1;
        }
    }
    for (;i<argc;i++) {
        struct stat st;
        if (stat(argv[i],&st) || volume(st.st_dev ? st.st_dev : 2,unit)) {
            perror(argv[i]);
            rc=1;
        }
    }
    return rc;
}

static unsigned unit=1024;
static int summary,all,errors;
static uint64_t disk_usage(const char *path,int depth) {
    struct stat st;
    if(lstat(path,&st)) {perror(path);errors=1;return 0;}
    uint64_t bytes=st.st_blocks*512ULL;
    if(S_ISDIR(st.st_mode)) {
        int n;
        char *list=names(path,&n);
        if(!list) {perror(path);errors=1;return bytes;}
        for(int i=0;i<n;i++) {
            char *base=list+i*256;
            if(DOT_OR_DOTDOT(base))continue;
            char *child=join(path,base);
            bytes+=disk_usage(child,depth+1);
            free(child);
        }
        free(list);
    }
    if(!depth || (!summary && (all || S_ISDIR(st.st_mode))))
        printf("%s\t%s\n",make_human_readable_str(bytes,1,unit),path);
    return bytes;
}

int main(int argc,char **argv) {
    if(!strcmp(TOOL,"df"))return df_main(argc,argv);
    int c;
    while((c=getopt(argc,argv,"hkbmas"))!=-1) {
        switch(c) {
        case 'h':unit=0;break;
        case 'b':unit=1;break;
        case 'k':unit=1024;break;
        case 'm':unit=1024*1024;break;
        case 'a':all=1;break;
        case 's':summary=1;break;
        default:usage();
        }
    }
    if(!strcmp(TOOL,"free")) {
        FILE *f=fopen("/proc/meminfo","r");
        if(!f)die("meminfo");
        unsigned total,avail;
        if(fscanf(f,"MemTotal: %u kB MemFree: %u kB",&total,&avail)!=2)return 1;
        fclose(f);
        puts("             total         used         free");
        printf("Mem:  %12s %12s %12s\n",make_human_readable_str(total,1024,unit),
               make_human_readable_str(total-avail,1024,unit),make_human_readable_str(avail,1024,unit));
        return 0;
    }
    if(optind==argc)disk_usage(".",0);
    while(optind<argc)disk_usage(argv[optind++],0);
    return errors;
}
