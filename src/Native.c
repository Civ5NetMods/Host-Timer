// Offline checks on copied PE sections. No code from a sample is executed.
#include "Module.c"
#define CHECK(a) do{if(!(a))return __LINE__;}while(0)
static void put(CivByte *at,U v){__builtin_memcpy(at,&v,4);}
// Exercise the actual dispatch code using only local stubs.
static U mainGame[84],obj,paused,releases,sends;
static float elapsed,expectedWorld;
static U __stdcall mockHost(U *p){return p==&obj?0:64;}
static U __stdcall mockTurn(U *p){return p==&obj?8:0;}
static unsigned char __stdcall mockNetwork(U *p){return p==&obj;}
static unsigned char __stdcall mockPause(U *p){return p==&obj&&paused;}
static void __stdcall mockDrop(U *p){if(p==&obj)releases++;}
static void __stdcall mockClock(U *p,float *a,float *c){
    if(p==&obj){*a=elapsed<0.5f?elapsed:elapsed-0.5f;*c=elapsed;}
}
static U *__cdecl mockGame(U **p){*p=&obj;return (U *)p;}
static U *__stdcall mockQuery(U *p){return p;}
static U *__thiscall mockBuild(U *m,float a,float c){
    m[0]=path.table;m[1]=1;m[4]=0xa0;
    m[12]=ciWord((CivByte *)&a);m[13]=ciWord((CivByte *)&c);
    return m;
}
static void __thiscall mockSend(U *s,U *m,U all){
    float a=elapsed<0.5f?expectedWorld:expectedWorld-0.5f,c=expectedWorld;
    if(s[0]==path.session&&all==1&&m[4]==0xa0&&m[12]==ciWord((CivByte *)&a)&&
       m[13]==ciWord((CivByte *)&c))sends++;
}
static int shorten(U host,U turn,U limit,U elapsedMs,U left,U automatic){
    return sendLimit(host,turn,limit,elapsedMs,left,automatic)==0;
}
static int fakeSession(void){
    static U manager[76],players[10],sessionData[34],methodsTable[20],count[10];
    static U context,managerRef,ai,ended;
    available=initialized=1;base=paused=releases=sends=lastSend=0;
    path=(Path){.game=(U)mockGame,.game2=(U)mockQuery,.create=(U)mockBuild,
        .session=(U)methodsTable,.context=(U)&context,.manager=(U)&managerRef,
        .ai=(U)&ai,.ended=(U)&ended,.count=(U)count,.broadcast=(U)mockSend,.table=7};
    context=(U)mockGame;managerRef=(U)manager;manager[0]=(U)sessionData;
    methodsTable[19]=(U)mockSend;sessionData[0]=(U)methodsTable;sessionData[8]=(U)players;
    players[9]=5;count[1]=256;ai=8;ended=7;
    elapsed=40;expectedWorld=150;
    obj=(U)mainGame;mainGame[1]=(U)mockDrop;mainGame[3]=(U)mockHost;mainGame[5]=(U)mockTurn;
    mainGame[18]=(U)mockTurn;mainGame[49]=(U)mockNetwork;mainGame[51]=(U)mockPause;
    mainGame[83]=(U)mockClock;
    CHECK(!shorten(1,8,180,40000,30,0));
    CHECK(!shorten(0,7,180,40000,30,0));
    manager[74]=4;
    CHECK(!shorten(0,8,180,40000,30,0));manager[74]=0;
    ended=8;CHECK(!shorten(0,8,180,40000,30,0));ended=7;
    paused=1;CHECK(!shorten(0,8,180,40000,30,0));paused=0;
    CHECK(releases==1&&!sends);
    CHECK(shorten(0,8,180,40000,30,0)&&sends==1&&releases==3);
    CHECK(!shorten(0,8,180,40000,15,0)&&sends==1);
    // No remote human players. Both paths must still broadcast to the host.
    lastSend=0;count[1]=0;
    CHECK(!shorten(0,8,180,40000,30,0));
    players[9]=2;
    CHECK(!shorten(0,8,180,500,90,1));
    players[9]=0;
    CHECK(!shorten(0,8,180,40000,30,0));
    players[9]=1;players[2]=1;
    CHECK(!shorten(0,8,180,40000,30,0));
    players[2]=0;paused=1;
    CHECK(!shorten(0,8,180,40000,30,0)&&sends==1);
    paused=0;
    manager[74]=4;CHECK(!shorten(0,8,180,40000,30,0));manager[74]=0;
    ai=7;CHECK(!shorten(0,8,180,40000,30,0));ai=8;
    ended=8;CHECK(!shorten(0,8,180,40000,30,0));ended=7;
    count[1]=512;CHECK(!shorten(0,8,180,40000,30,0));count[1]=0;
    CHECK(shorten(0,8,180,40000,30,0)&&sends==2);
    lastSend=0;elapsed=0.5f;expectedWorld=90.5f;
    CHECK(shorten(0,8,180,500,90,1)&&sends==3);
    lastSend=0;expectedWorld=13.5f;
    CHECK(!shorten(0,8,43,500,15,1)&&sends==3);
    CHECK(!shorten(0,8,43,500,29,1)&&sends==3);
    elapsed=15;expectedWorld=28;
    CHECK(shorten(0,8,43,15000,15,0)&&sends==4);
    lastSend=0;elapsed=0.5f;expectedWorld=13.5f;
    CHECK(shorten(0,8,43,500,30,1)&&sends==5);
    lastSend=0;elapsed=0;
    CHECK(!shorten(0,8,43,0,30,1));
    elapsed=0.015625f;expectedWorld=13.015625f;
    CHECK(!shorten(0,8,43,16,15,0));
    CHECK(shorten(0,8,43,16,30,1)&&sends==6);
    lastSend=0;players[9]=5;count[1]=256;
    CHECK(shorten(0,8,43,16,30,1)&&sends==7);
    CHECK(!shorten(0,8,43,16,30,1)&&sends==7);
    lastSend=0;elapsed=0.25f;expectedWorld=60.25f;
    CHECK(shorten(0,8,180,250,120,1)&&sends==8);
    elapsed=60.375f;expectedWorld=90;
    CHECK(shorten(0,8,180,60375,90,0)&&sends==9);
    CHECK(!shorten(0,8,180,60375,60,0)&&sends==9);
    for(U left=30;left<=90;left+=30){
        lastTurn=7;elapsed=0.015625f;expectedWorld=(float)(180-left);
        CHECK(shorten(0,8,180,16,left,0)&&sends==9+left/30);
    }
    return 0;
}
__declspec(dllexport) int Check(CivByte *b,U size,U sessionVA){
    U origin=ciWord(b+ciWord(b+60)+52);
    CivImage i;Path p;
    CHECK(ciSections(&i,b,origin,size));
    CHECK(resolve(&i,&p));
    CHECK(origin+p.session==sessionVA);
    U bad[]={p.create+2,p.game+7,p.game2+1,ciAbs(&i,p.table+16)+100,p.broadcast+16};
    for(U k=0;k<sizeof bad/sizeof *bad;k++){
        Path reject;
        b[bad[k]]^=1;
        CHECK(!resolve(&i,&reject));
        b[bad[k]]^=1;
    }
    U site=0;
    for(U k=i.code.start;k<i.code.end-75;k++)if(b[k]==0xe8&&ciCall(&i,k)==p.create&&
        b[k-54]==0xe8&&ciCall(&i,k-54)==p.game2){site=k-54;break;}
    CHECK(site!=0);
    U copy=i.code.start+256;
    for(U k=0;k<75;k++)b[copy+k]=b[site+k];
    put(b+copy+1,p.game2-copy-5);put(b+copy+55,p.create-copy-59);
    CHECK(!resolve(&i,&p));
    b[site]=0;
    CHECK(resolve(&i,&p));
    U h[10]={0};h[9]=5;
    CHECK(roster(h,0)&&!roster(h,1));h[2]=1;CHECK(!roster(h,0));h[1]=1;CHECK(roster(h,1));
    h[9]=1;CHECK(roster(h,1));h[9]=65;CHECK(!roster(h,1));
    float a=39.5f,c=40;
    CHECK(!plan(180,40000,150,0,&a,&c));
    CHECK(!plan(180,40000,0,0,&a,&c));
    CHECK(!plan(180,45000,30,0,&a,&c));
    CHECK(plan(180,40000,30,0,&a,&c)&&a==149.5f&&c==150);
    CHECK(!plan(180,150000,30,0,&a,&c));
    a=0.25f;c=0.5f;
    CHECK(plan(180,500,90,1,&a,&c)&&a==90.25f&&c==90.5f);
    CHECK(!plan(180,90500,60,1,&a,&c));
    return fakeSession();
}
