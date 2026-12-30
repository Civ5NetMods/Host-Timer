// Offline checks on copied PE sections. No code from a sample is executed.
#define HOST_TIMER_WINDOW_TEST
static unsigned windowThread,windowAvailable,iconic,restoreDuringRead;
static int fakeWindow;
static void *GetActiveWindow(void){return windowAvailable?&fakeWindow:0;}
static unsigned GetWindowThreadProcessId(void *w,unsigned *unused){
    (void)unused;
    return w==&fakeWindow?windowThread:0;
}
static int IsIconic(void *w){return w==&fakeWindow && iconic;}
#include "Module.c"
#define CHECK(a) do{if(!(a))return __LINE__;}while(0)
static void put(CivByte *at,U v){__builtin_memcpy(at,&v,4);}
// Exercise the actual dispatch code using only local stubs.
static U mainGame[84],obj,paused,releases,sends,gameTurn;
static U preTable[27],pre,ctxTable[9],ctx,preDrops,ctxDrops;
static float elapsed,expectedWorld,turnLength;
static U __stdcall mockHost(U *p){return p==&obj?0:64;}
static U __stdcall mockTurn(U *p){return p==&obj?gameTurn:0;}
static U *__stdcall mockPreGame(U *p){return p==&ctx?&pre:0;}
static U *__cdecl mockContext(void){return &ctx;}
static float __stdcall mockLength(U *p){
    if(restoreDuringRead)iconic=0;
    return p==&pre?turnLength:0;
}
static void __stdcall mockRelease(U *p){if(p==&pre)++preDrops;if(p==&ctx)++ctxDrops;}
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
static void tick(float progress,U now){
    C5MLCall event={0};
    __builtin_memcpy(event.args,&progress,4);
    progressEvent(&event);
    backgroundTick(now);
}
static int fakeSession(void){
    static U manager[76],players[10],sessionData[34],methodsTable[20],count[10];
    static U context,managerRef,ai,ended;
    available=initialized=1;base=paused=releases=sends=history.room=0;
    path=(Path){.game=(U)mockGame,.game2=(U)mockQuery,.create=(U)mockBuild,
        .session=(U)methodsTable,.context=(U)&context,.manager=(U)&managerRef,
        .ai=(U)&ai,.ended=(U)&ended,.count=(U)count,.broadcast=(U)mockSend,.table=7};
    context=(U)mockGame;managerRef=(U)manager;manager[0]=(U)sessionData;
    methodsTable[19]=(U)mockSend;sessionData[0]=(U)methodsTable;sessionData[8]=(U)players;
    players[9]=5;count[1]=256;ai=8;ended=7;
    gameTurn=8;elapsed=40;expectedWorld=150;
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
    history.at-=3000;resetWatch();
    CHECK(currentHistory(0,8)&&history.manual&&!currentHistory(1,8)&&!currentHistory(0,9));
    CHECK(!shorten(0,8,180,40000,30,0)&&sends==1);
    U other[34]={0};other[0]=sessionData[0];other[8]=sessionData[8];
    manager[0]=(U)other;CHECK(!currentHistory(0,8));manager[0]=(U)sessionData;
    CHECK(!shorten(0,8,180,40000,15,0)&&sends==1);
    // No remote human players. Both paths must still broadcast to the host.
    history.room=0;count[1]=0;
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
    history.room=0;elapsed=0.5f;expectedWorld=90.5f;
    CHECK(shorten(0,8,180,500,90,1)&&sends==3);
    history.room=0;expectedWorld=13.5f;
    CHECK(!shorten(0,8,43,500,15,1)&&sends==3);
    CHECK(!shorten(0,8,43,500,29,1)&&sends==3);
    elapsed=15;expectedWorld=28;
    CHECK(shorten(0,8,43,15000,15,0)&&sends==4);
    history.room=0;elapsed=0.5f;expectedWorld=13.5f;
    CHECK(shorten(0,8,43,500,30,1)&&sends==5);
    history.room=0;elapsed=0;
    CHECK(!shorten(0,8,43,0,30,1));
    elapsed=0.015625f;expectedWorld=13.015625f;
    CHECK(!shorten(0,8,43,16,15,0));
    CHECK(shorten(0,8,43,16,30,1)&&sends==6);
    history.room=0;players[9]=5;count[1]=256;
    CHECK(shorten(0,8,43,16,30,1)&&sends==7);
    CHECK(!shorten(0,8,43,16,30,1)&&sends==7);
    history.room=0;elapsed=0.25f;expectedWorld=60.25f;
    CHECK(shorten(0,8,180,250,120,1)&&sends==8);
    elapsed=60.375f;expectedWorld=90;
    CHECK(!shorten(0,8,180,60375,90,0));
    history.pending=0;
    CHECK(shorten(0,8,180,60375,90,0)&&sends==9);
    CHECK(!shorten(0,8,180,60375,60,0)&&sends==9);
    for(U left=30;left<=90;left+=30){
        history.turn=7;elapsed=0.015625f;expectedWorld=(float)(180-left);
        CHECK(shorten(0,8,180,16,left,0)&&sends==9+left/30);
    }
    // Keep the UI asleep for ten consecutive turns. The real dispatch
    // must use each new duration, and must preserve the player clock delta.
    history.pending=0;
    ctxTable[1]=(U)mockRelease;ctxTable[7]=(U)mockPreGame;
    ctx=(U)ctxTable;context=(U)mockContext;
    preTable[1]=(U)mockRelease;preTable[26]=(U)mockLength;pre=(U)preTable;
    preDrops=ctxDrops=0;
    bound(1u<<ClockGroup);setCap(0,8,90,0,100);CHECK(!watch.cap);
    bound(AllGroups);
    windowAvailable=windowThread=iconic=restoreDuringRead=0;
    setCap(0,8,90,0,100);CHECK(!watch.cap);
    windowAvailable=1;
    setCap(0,8,90,0,100);CHECK(!watch.cap);
    windowThread=GetCurrentThreadId();
    setCap(0,8,90,0,100);CHECK(watch.cap && watch.window==&fakeWindow);
    U before=sends;
    elapsed=0.625f;turnLength=139;expectedWorld=49.625f;
    tick(elapsed/turnLength,500);CHECK(!preDrops && watch.through==8);
    gameTurn=ai=9;
    // Visible, no UI heartbeat for several seconds, even after losing focus.
    windowAvailable=0;
    U reads=releases;
    for(U t=200;t<5000;t+=16)tick(elapsed/turnLength,t);
    CHECK(!preDrops && releases==reads && sends==before && head==0);
    iconic=1;windowThread=0;
    tick(elapsed/turnLength,5001);CHECK(releases==reads && sends==before);
    windowThread=GetCurrentThreadId();
    backgroundTick(5002);CHECK(!preDrops); // discarded sample cannot be replayed
    paused=1;tick(elapsed/turnLength,810);paused=0;
    manager[74]=4;tick(elapsed/turnLength,820);manager[74]=0;
    players[2]=1;tick(elapsed/turnLength,830);players[2]=0;
    ended=ai;tick(elapsed/turnLength,840);ended=8;
    ai=10;tick(elapsed/turnLength,850);ai=9;
    CHECK(!preDrops && sends==before);
    tick(0.06f,900);CHECK(preDrops==1 && sends==before);
    elapsed=3.1f;tick(elapsed/turnLength,950);CHECK(sends==before);
    elapsed=0.625f;
    for(U t=9;t<19;t++){
        gameTurn=ai=t;
        turnLength=t%2?139:142;expectedWorld=turnLength-90+elapsed;
        tick(elapsed/turnLength,1000+t*1000);
        CHECK(sends==before+t-8 && watch.sent==t && watch.shift==(U)turnLength-90);
        tick(elapsed/turnLength,1001+t*1000);
        history.at-=3000; // the time-based cooldown alone must not guard this case
        CHECK(!shorten(0,t,(U)turnLength,625,90,1) && sends==before+t-8);
    }
    CHECK(preDrops==12 && ctxDrops==preDrops);
    gameTurn=ai=19;turnLength=75;tick(elapsed/turnLength,21000);
    CHECK(watch.through==19 && watch.sent==18 && sends==before+10);
    gameTurn=ai=20;turnLength=142;expectedWorld=52.625f;
    CHECK(!shorten(0,20,142,625,90,1));
    restoreDuringRead=1;
    tick(elapsed/turnLength,21900);
    CHECK(!iconic && watch.through==19 && sends==before+10);
    restoreDuringRead=0;
    CHECK(shorten(0,20,142,625,90,1));
    iconic=1;
    tick(elapsed/turnLength,22000);CHECK(sends==before+11);
    // A real minimize is sufficient even with a fresh UI heartbeat.
    gameTurn=ai=21;watch.heartbeat=22999;
    tick(elapsed/turnLength,22999);CHECK(sends==before+11);
    history.pending=0;
    tick(elapsed/turnLength,23000);
    CHECK(sends==before+12 && watch.sent==21 && watch.shift==52);
    iconic=0;history.at-=3000;
    CHECK(!shorten(0,21,142,625,90,1) && sends==before+12);
    resetWatch();gameTurn=ai=22;iconic=1;tick(elapsed/turnLength,24000);
    CHECK(!watch.cap && !watch.window && sends==before+12);
    windowAvailable=1;
    setCap(0,21,90,0,24001);
    // Choosing 60 while the 90-second limit is waiting does not consume turn 22.
    setCap(0,22,60,90,24002);
    tick(elapsed/turnLength,24003);
    CHECK(sends==before+13 && history.shift==52 && history.background && history.before==625);
    gameTurn=ai=23;expectedWorld=82.625f;
    tick(elapsed/turnLength,25000);CHECK(sends==before+14 && history.shift==82);
    gameTurn=ai=24;finishCap(0,24);
    tick(elapsed/turnLength,26000);CHECK(sends==before+14);
    gameTurn=ai=25;setCap(0,25,0,60,27000);
    tick(elapsed/turnLength,27001);CHECK(sends==before+15 && history.shift==82);
    resetWatch();history.at-=4000;iconic=0;
    CHECK(currentHistory(0,25) && history.shift==82 && !history.manual);
    elapsed=85.6f;CHECK(!shorten(0,25,142,85600,15,0));
    elapsed=97;expectedWorld=127;
    CHECK(shorten(0,25,142,97000,15,0)&&sends==before+16);
    CHECK(history.manual && history.shift==82);
    resetWatch();
    return 0;
}
__declspec(dllexport) int Check(CivByte *b,U size,U sessionVA){
    U origin=ciWord(b+ciWord(b+60)+52);
    CivImage i;Path p;
    CHECK(ciSections(&i,b,origin,size));
    CHECK(resolve(&i,&p));
    CHECK(origin+p.session==sessionVA);
    Observers hooks=observers(&i,&p);
    CHECK(hooks.frame && hooks.update);
    CHECK(hooks.timer && hooks.producer);
    U slots[]={hooks.frame,hooks.timer};
    for(U k=0;k<2;k++){
        U site=slots[k],fn=ciAbs(&i,site);
        b[fn]^=1;
        CHECK(!(k?timerSlot(&i):frameSlot(&i,&p)));
        b[fn]^=1;
        U spare=i.ro.start,old=ciWord(b+spare);
        put(b+spare,origin+fn);
        CHECK(!(k?timerSlot(&i):frameSlot(&i,&p)));
        put(b+spare,old);
    }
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
