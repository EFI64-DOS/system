// SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-or-later
// Convert the 32x32 indexed and RGBA Kenney PNGs to the GUI's grayscale ABI.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>
typedef unsigned char byte;
static unsigned be32(const byte *p) {
    return (unsigned)p[0]<<24 | p[1]<<16 | p[2]<<8 | p[3];
}
static int paeth(int a, int b, int c) {
    int x=abs(b-c), y=abs(a-c), z=abs(a+b-2*c);
    return x<=y && x<=z ? a : y<=z ? b : c;
}
static int shape(const char *name,const char *role,int x,int y) {
    byte png[65536], compressed[65536], rows[32*129], palette[768], alpha[256];
    memset(alpha,255,sizeof alpha);
    FILE *in=fopen(name,"rb");
    if (!in) return 1;
    size_t size=fread(png,1,sizeof png,in), n=0, colors=0;
    fclose(in);
    if (size<33 || memcmp(png,"\211PNG\r\n\032\n",8) || be32(png+8)!=13 ||
        memcmp(png+12,"IHDR",4) || be32(png+16)!=32 || be32(png+20)!=32 ||
        png[24]!=8 || (png[25]!=3 && png[25]!=6) || png[28]) return 1;
    for (size_t i=8; i+12<=size; ) {
        size_t len=be32(png+i);
        byte *tag=png+i+4, *data=tag+4;
        if (len>size-i-12 || crc32(0,tag,len+4)!=be32(data+len)) return 1;
        if (!memcmp(tag,"IDAT",4)) {
            memcpy(compressed+n,data,len);
            n+=len;
        } else if (!memcmp(tag,"PLTE",4)) {
            if (len>sizeof palette || len%3) return 1;
            memcpy(palette,data,len);
            colors=len/3;
        } else if (!memcmp(tag,"tRNS",4)) {
            if (len>sizeof alpha) return 1;
            memcpy(alpha,data,len);
        }
        i+=len+12;
    }
    int step=png[25]==3 ? 1 : 4, pitch=32*step+1;
    z_stream stream = {0};
    stream.next_in=compressed;
    stream.avail_in=n;
    stream.next_out=rows;
    stream.avail_out=sizeof rows;
    if (inflateInit(&stream)!=Z_OK) return 1;
    int status=inflate(&stream,Z_FINISH);
    if (inflateEnd(&stream)!=Z_OK || status!=Z_STREAM_END || stream.total_out!=32*pitch) return 1;
    printf("static const Pointer pointer%s = {%d, %d, {\n",role,x,y);
    for (int r=0;r<32;r++) {
        byte *row=rows+pitch*r+1;
        printf("    {");
        for (int j=0;j<32*step;j++) {
            byte *p=row+j;
            int a=j>=step?p[-step]:0, b=r?p[-pitch]:0, c=r && j>=step?p[-pitch-step]:0;
            switch(row[-1]) {
                case 0: break;
                case 1: *p+=a; break;
                case 2: *p+=b; break;
                case 3: *p+=(a+b)/2; break;
                case 4: *p+=paeth(a,b,c); break;
                default: return 1;
            }
            if ((j+1)%step) continue;
            if (step==1 && *p>=colors) return 1;
            byte *rgb=step==1 ? palette+3*(*p) : p-3;
            unsigned opacity=step==1 ? alpha[*p] : *p;
            printf("%s%d",j>=step?",":"",opacity<128?0:1+(rgb[0]+rgb[1]+rgb[2])*254/765);
        }
        puts("},");
    }
    puts("}};");
    return 0;
}
int main(void) {
    puts("// Generated from Kenney Cursor Pack 1.1 (CC0).\n#pragma once\nenum { POINTER_SIZE = 32 };\n"
         "typedef struct {\n    int hotX, hotY;\n    unsigned char pixels[POINTER_SIZE][POINTER_SIZE];\n} Pointer;\n");
    if (shape("pointer_b.png","Arrow",10,7) || shape("hand_small_point.png","Link",11,6) ||
        shape("hand_small_open.png","Grab",16,16) || shape("hand_small_closed.png","Drag",16,16) ||
        shape("resize_a_diagonal_mirror.png","Resize",16,16)) return 1;
    puts("\nstatic inline unsigned pointerColor(unsigned shade) {\n"
         "    return ((shade - 1) * 255 / 254) * 0x010101u;\n}");
    return fflush(stdout)!=0;
}
