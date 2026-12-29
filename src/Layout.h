#pragma once
#include "Civ5Image.h"
typedef unsigned U;
typedef struct {
    U create,table,game,game2,context,session,manager,ai,ended,count,broadcast,slice;
} Path;
static int guid(const CivImage *i,U p){
    static const U id[]={0x19ee7781,0x414ec484,0x4eb7c997,0x7e6e04bf};
    if(!ciIn(i->ro,p,16))return 0;
    for(U k=0;k<4;k++)if(ciWord(i->bytes+p+4*k)!=id[k])return 0;
    return 1;
}
// Follow the game's paired getter, constructor and sender. Check the
// receiving method and both serialization directions independently.
static int clockPath(const CivImage *i,U p,Path *d){
    static const unsigned short site[]={1,55},ctor[]={9,36},base[]={16};
    static const unsigned short q[]={9,22,31,40},fmt[]={25,33},io[]={10,21,32};
    static const unsigned short rx[]={12,45,60,69,78},game[]={1};
    static const char name[]="NetTurnTimerSync : m_fCurTurnTime=%f m_fTurnStartTime=%f";
    if(!ciShape(i,p,75,0x79517bc1,CIV_MOVES(site)))return 0;
    U get=ciCall(i,p),create=ciCall(i,p+54);
    if(!ciShape(i,get,54,0xc64eaf4f,CIV_MOVES(q))||
       !ciShape(i,create,51,0x18cf9ce0,CIV_MOVES(ctor)))return 0;
    U init=ciCall(i,create+8),v=ciAbs(i,create+36);
    if(!ciShape(i,init,60,0xe149a55e,CIV_MOVES(base))||!ciIn(i->ro,ciAbs(i,init+16),4)||
       !ciIn(i->ro,v,20)||(v&3)||!ciIn(i->code,ciAbs(i,v),1))return 0;
    U f=ciAbs(i,v+4),receive=ciAbs(i,v+16);
    if(!ciShape(i,f,43,0xa30d1a0c,CIV_MOVES(fmt))||
       !ciShape(i,receive,146,0x453302df,CIV_MOVES(rx))||ciSingleSlot(i,receive)!=v+16)return 0;
    U str=ciAbs(i,f+25);
    if(!ciIn(i->ro,str,sizeof name))return 0;
    for(U k=0;k<sizeof name;k++)if(i->bytes[str+k]!=name[k])return 0;
    for(U k=0;k<4;k++){
        if(ciAbs(i,get+q[k])!=ciAbs(i,get+q[0])+4*k||
           ciAbs(i,receive+rx[k+1])!=ciAbs(i,receive+rx[1])+4*k)return 0;
    }
    if(!guid(i,ciAbs(i,get+q[0]))||!guid(i,ciAbs(i,receive+rx[1])))return 0;
    for(U k=8;k<=12;k+=4){
        U s=ciAbs(i,v+k);
        if(!ciShape(i,s,41,0xdb0197e1,CIV_MOVES(io))||
           !ciIn(i->code,ciCall(i,s+9),1)||!ciIn(i->code,ciCall(i,s+20),1)||
           ciCall(i,s+20)!=ciCall(i,s+31))return 0;
    }
    U g=ciCall(i,receive+11);
    if(!ciShape(i,g,46,0xbfc02ab6,CIV_MOVES(game)))return 0;
    U ctx=ciAbs(i,g+1);
    if(!ciIn(i->data,ctx,4)||(ctx&3))return 0;
    d->create=create;d->table=v;d->game=g;d->game2=get;d->context=ctx;
    return 1;
}
// Identify the manager used for broadcasts and the turn/AI stamps shared
// by the regular slice path. No dependency on a writable dispatch slot.
static int slicePath(const CivImage *i,U s,Path *d){
    static const unsigned short head[]={8,19,32,48,63,68,74},gate[]={1,24,75,83,113};
    static const unsigned short moves[]={2,8,18,24,37};
    if(!ciShape(i,s,84,0xc4d70c5e,CIV_MOVES(head))||
       !ciShape(i,s+193,136,0x0bf21755,CIV_MOVES(gate))||
       !ciShape(i,s+774,64,0x096259b0,CIV_MOVES(moves)))return 0;
    U count=ciAbs(i,s+8),mgr=ciAbs(i,s+19),ai=ciAbs(i,s+268),ended=ciAbs(i,s+276);
    if(((count|mgr|ended)&3)||!ciIn(i->data,count-4,36)||!ciIn(i->data,mgr,4)||
       !ciIn(i->data,ended,16)||ended+12!=ai||ciAbs(i,s+194)!=count-4||
       ciAbs(i,s+74)!=count||ciAbs(i,s+782)!=count||ciAbs(i,s+776)!=count-4)return 0;
    d->count=count;d->ai=ai;d->ended=ended;d->manager=mgr;d->slice=s;
    return 1;
}
static int resolve(const CivImage *i,Path *out){
    static const unsigned short room[]={12};
    Path d={0};U site=0,slice=0;
    for(U k=i->code.start;k<=i->code.end-75;k++){
        U w=ciWord(i->bytes+k);
        if((w&255)==0xe8&&i->bytes[k+54]==0xe8&&clockPath(i,k,&d)){
            if(site)return 0;
            site=k;
        }
        if(w==0x00b0ec81&&slicePath(i,k,&d)){
            if(slice)return 0;
            slice=k;
        }
        if(w==0x83ec8b55&&(ciShape(i,k,60,0x39785980,CIV_MOVES(room))||
                           ciShape(i,k,60,0xb0be76bc,CIV_MOVES(room)))){
            if(d.broadcast||!ciIn(i->code,ciCall(i,k+11),1))return 0;
            d.broadcast=k;
        }
    }
    if(!site||!slice||!d.broadcast||ciCall(i,slice+216)!=d.game)return 0;
    for(U v=i->ro.start;v<=i->ro.end-0x1a4;v+=4){
        U fn=ciAbs(i,v+0x8c);
        if(!ciIn(i->code,fn,4)||ciWord(i->bytes+fn)!=0x8bf18b56||
           !ciShape(i,fn,44,0x79a3e332,0,0)||!ciShape(i,ciAbs(i,v+0x90),44,0xf14b3a06,0,0))continue;
        if(d.session||!ciIn(i->code,ciAbs(i,v+0x124),4)||
           ciWord(i->bytes+ciAbs(i,v+0x124))!=0xc320418b)return 0;
        d.session=v;
    }
    if(!d.session)return 0;
    U current=ciAbs(i,d.session+0x4c);
    if(current!=d.broadcast&&current<i->data.end)return 0;
    *out=d;return 1;
}

typedef struct {U timer,producer,frame,update;} Observers;
// Identify the timer event producer by the type and layout of its queue.
static U timerSlot(const CivImage *i){
    static const unsigned short update[]={1},reserve[]={1,13,42};
    U found=0;
    for(U p=i->code.start;p<=i->code.end-8;p++){
        if(ciWord(i->bytes+p)!=0xe904e983)continue;
        U fn=ciCall(i,p+3);
        if(!ciShape(i,fn,18,0xd9f6fc20,CIV_MOVES(update)))continue;
        U r=ciCall(i,fn);
        if(!ciShape(i,r,83,0x048bd0d0,CIV_MOVES(reserve)))continue;
        U queue=ciAbs(i,r+1),slot=ciSingleSlot(i,p);
        if(!slot || !ciIn(i->ro,ciAbs(i,r+42),4) || (queue&3) ||
           !ciIn(i->data,queue,0x1001004) || ciAbs(i,r+13)!=queue+0xc80)continue;
        if(found)return 0;
        found=slot;
    }
    return found;
}
// NetProxy must poll the same manager and send the same turn slice we
// already validated, including the readiness check and the slice counter.
static U frameSlot(const CivImage *i,const Path *d){
    static const unsigned short frame[]={1,12,20},send[]={1,29,44},item[]={2,16,21,32,45,54,60,65,71};
    U found=0;
    for(U slot=i->ro.start;slot<=i->ro.end-4;slot+=4){
        U f=ciAbs(i,slot);
        if(!ciIn(i->code,f,27) || i->bytes[f]!=0xe8 ||
           !ciShape(i,f,27,0x4d555b1a,CIV_MOVES(frame)) || ciAbs(i,f+12)!=d->manager ||
           !ciShape(i,ciCall(i,f+19),32,0x04afe126,0,0))continue;
        U s=ciCall(i,f),a=s+167;
        if(!ciShape(i,s,51,0x8e4b5099,CIV_MOVES(send)) || !ciIn(i->code,s,253) ||
           ciAbs(i,s+29)!=d->manager || ciCall(i,s+43)!=ciCall(i,d->slice+31) ||
           ciAbs(i,s+60)!=d->count+5 || !ciShape(i,a,86,0xf81563b5,CIV_MOVES(item)) ||
           ciAbs(i,a+2)!=d->count+4 || ciAbs(i,a+21)!=d->count-4 || ciAbs(i,a+32)!=d->manager ||
           ciAbs(i,a+65)!=d->count+24)continue;
        U table=ciAbs(i,a+45);
        if(!ciIn(i->ro,table,20) || ciAbs(i,table+16)!=d->slice)continue;
        if(found)return 0;
        found=slot;
    }
    return found;
}
static Observers observers(const CivImage *i,const Path *d){
    U timer=timerSlot(i),frame=frameSlot(i,d);
    return (Observers){timer,timer?ciAbs(i,timer):0,frame,frame?ciAbs(i,frame):0};
}
