// SPDX-License-Identifier: MIT
// Construct a new UEFI removable-media disk. Never open a device or input for writing.
#include "efs.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <time.h>

enum {
    ESP=2048, SECTORS=6144, FAT=24, ROOT=1+2*FAT, DATA=ROOT+32,
    SYSTEM=ESP+SECTORS, BLOCKS=EFS_MIB*256, BYTES=SYSTEM*512+BLOCKS*EFS_BLOCK_SIZE
};
static unsigned char *disk;

static void put16(unsigned char *p,unsigned x) {
    p[0]=x; p[1]=x>>8;
}
static void put32(unsigned char *p,unsigned x) {
    put16(p,x); put16(p+2,x>>16);
}
static void partition(unsigned char *p,unsigned type,unsigned start,unsigned count) {
    p[4]=type;
    put32(p+8,start);
    put32(p+12,count);
}
static void entry(unsigned char *p,const char *name,unsigned cluster,unsigned length) {
    memcpy(p,name,11);
    p[11]=length?32:16;
    put16(p+26,cluster);
    put32(p+28,length);
}

static int firmware(void) {
    partition(disk+446,0xef,ESP,SECTORS);
    partition(disk+462,0xea,SYSTEM,BLOCKS*8);
    put16(disk+510,0xaa55);
    unsigned char *v=disk+ESP*512,*fat=v+512,*efi=v+DATA*512,*boot=efi+512;
    // Pair the ESP with the EFS partition for the kernel mount scan.
    memcpy(v+432,"EFI64VB1",8);
    memcpy(v,"\xeb\x3c\x90" "EFI64DOS",11);
    put16(v+11,512); v[13]=1; put16(v+14,1); v[16]=2;
    put16(v+17,512); put16(v+19,SECTORS); v[21]=0xf8;
    put16(v+22,FAT); put16(v+24,63); put16(v+26,255); put32(v+28,ESP);
    v[36]=0x80; v[38]=0x29; put32(v+39,0x45464936);
    memcpy(v+43,"EFI64-DOS  FAT16   ",19);
    put16(v+510,0xaa55);
    entry(v+ROOT*512,"EFI        ",2,0);
    entry(efi,".          ",2,0);
    entry(efi+32,"..         ",0,0);
    entry(efi+64,"BOOT       ",3,0);
    entry(boot,".          ",3,0);
    entry(boot+32,"..         ",2,0);
    FILE *fp=fopen("BOOTX64.EFI","rb");
    if (!fp) return 1;
    size_t len=fread(boot+512,1,(SECTORS-DATA-2)*512,fp);
    int bad=ferror(fp) || !feof(fp) || len<64 || memcmp(boot+512,"MZ",2);
    fclose(fp);
    if (bad) return 1;
    entry(boot+64,"BOOTX64 EFI",4,len);
    put16(fat,0xfff8);
    for (unsigned i=1;i<4;i++) put16(fat+i*2,0xffff);
    unsigned last=3+(len+511)/512;
    for (unsigned i=4;i<=last;i++) put16(fat+i*2,i==last?0xffff:i+1);
    memcpy(fat+FAT*512,fat,FAT*512);
    return 0;
}

static int fetch(void *ctx,uint64_t b,void *p) {
    if (b>=BLOCKS) return 1;
    memcpy(p,(char *)ctx+b*EFS_BLOCK_SIZE,EFS_BLOCK_SIZE);
    return 0;
}
static int store(void *ctx,uint64_t b,const void *p) {
    if (b>=BLOCKS) return 1;
    memcpy((char *)ctx+b*EFS_BLOCK_SIZE,p,EFS_BLOCK_SIZE);
    return 0;
}
// In-memory writes complete synchronously. Publish only after unmount.
static int barrier(void *ctx) { (void)ctx; return 0; }
static int install(Efs *fs,const char *src,const char *dst) {
    static unsigned char buf[65536];
    FILE *fp=fopen(src,"rb");
    if (!fp) { perror(src); return 1; }
    size_t off=0,n;
    int err=efs_create(fs,dst,EFS_FILE);
    while (!err && (n=fread(buf,1,sizeof buf,fp))) {
        err=efs_write(fs,dst,off,buf,n);
        off+=n;
    }
    if (ferror(fp) || !off) err=1;
    fclose(fp);
    if (err) fprintf(stderr,"Failed to install %s (%d)\n",dst,err);
    return err;
}
static int populate(Efs *fs) {
    const char *dirs[]={"/bin","/etc","/etc/runit","/etc/service","/etc/service/tty1",
        "/home","/tmp","/usr","/usr/bin","/usr/lib","/usr/lib64","/usr/include","/usr/share"};
    for (unsigned i=0;i<sizeof dirs/sizeof *dirs;i++)
        if (efs_create_as(fs,dirs[i],EFS_DIR,0,0,strcmp(dirs[i],"/tmp") ? 0755 : 0777)) return 1;
    const char *scripts[]={"/etc/runit/1","/etc/runit/2","/etc/runit/3","/etc/service/tty1/run"};
    for (unsigned i=0;i<sizeof scripts/sizeof *scripts;i++) {
        char path[80];
        snprintf(path,sizeof path,"/src/os/runit%s",scripts[i]);
        if (install(fs,path,scripts[i])) return 1;
    }
#ifdef INCLUDE_ZLIB
    if (install(fs,"libz.dynll","/usr/lib64/libz.dynll")) return 1;
#endif
#include "packages.inc"
    return install(fs,"KERNEL.EXE","/KERNEL.EXE") ||
        install(fs,"RUNIT.EXE","/bin/RUNIT.EXE") ||
        install(fs,"RUNSVDIR.EXE","/bin/RUNSVDIR.EXE") ||
        install(fs,"LOGIN.EXE","/bin/LOGIN.EXE") ||
        install(fs,"sh.exe","/bin/sh.exe") ||
        efs_link(fs,"/bin/sh.exe","/bin/bash.exe") ||
        efs_create_as(fs,"/etc/dev-enroll",EFS_FILE,0,0,0600);
}
int main(void) {
    disk=calloc(1,BYTES);
    if (!disk || firmware()) { fputs("Cannot build ESP\n",stderr); return 1; }
    EfsDevice dev={disk+SYSTEM*512,BLOCKS,fetch,store,NULL,barrier};
    Efs *fs;
    if (efs_format(&dev,512) || efs_mount(&fs,&dev)) return 1;
    int err=populate(fs);
    efs_unmount(fs);
    if (err) return 1;
    put32((unsigned char *)dev.context+64,(unsigned)time(NULL)|1);
    if (efs_mount(&fs,&dev)) return 1;
    efs_unmount(fs);
    const char *name="efi64dos.img.new";
    int fd=open(name,O_WRONLY|O_CREAT|O_EXCL,0600);
    if (fd<0) { perror(name); return 1; }
    size_t pos=0;
    while (pos<BYTES) {
        ssize_t n=write(fd,disk+pos,BYTES-pos);
        if (n<=0) break;
        pos+=n;
    }
    err=pos!=BYTES || fsync(fd);
    if (close(fd) || err || rename(name,"efi64dos.img")) {
        unlink(name);
        return 1;
    }
    puts("Built efi64dos.img");
    return 0;
}
