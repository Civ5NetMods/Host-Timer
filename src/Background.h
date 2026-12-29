#pragma once
// Only the timer producer may run on a different thread. It publishes
// a float by value, never a borrowed object or a Lua reference.
static U sampleBits;
enum {ClockGroup=1,FrameGroup=2,AllGroups=(1u<<ClockGroup)|(1u<<FrameGroup),QuietMs=350};
static U groups;
static struct {
    U thread,host,cap,through,heartbeat,sent,shift;
} watch;
static void resetWatch(void){
    __atomic_store_n(&watch.thread,0,__ATOMIC_RELEASE);
    watch.host=watch.cap=watch.through=0;
    watch.heartbeat=watch.sent=watch.shift=0;
    __atomic_store_n(&sampleBits,0,__ATOMIC_RELEASE);
}
static void setCap(U id,U turn,U cap,U now){
    resetWatch();
    if((groups&AllGroups)!=AllGroups || id>=64 || turn>=0x7fffffffu || cap<30 || cap>999)return;
    watch.host=id;watch.cap=cap;watch.through=turn;watch.heartbeat=now;
    __atomic_store_n(&watch.thread,GetCurrentThreadId(),__ATOMIC_RELEASE);
}
static int configure(VM *L){
    setCap(lua_tointeger(L,1),lua_tointeger(L,2),lua_tointeger(L,3),GetTickCount());
    lua_pushinteger(L,watch.cap!=0);
    return 1;
}
static int heartbeat(VM *L){
    U turn=lua_tointeger(L,1);
    watch.heartbeat=GetTickCount();
    lua_pushinteger(L,watch.sent==turn?watch.shift:0);
    return 1;
}
static int progressEvent(C5MLCall *event){
    __atomic_store_n(&sampleBits,event->args[0],__ATOMIC_RELEASE);
    return 0;
}
static void backgroundTick(U now){
    U bits=__atomic_exchange_n(&sampleBits,0,__ATOMIC_ACQ_REL);
    if(!bits || !watch.cap || dispatching || now-watch.heartbeat<QuietMs)return;
    U turn=readAt(path.ai);
    if(turn<=watch.through || turn>=0x7fffffffu)return;
    float progress;
    __builtin_memcpy(&progress,&bits,sizeof progress);
    // A turn longer than the minimum cap is already past the three-second
    // window at >10% progress. Avoid querying GameCore for the rest of it.
    if(!(progress>0 && progress<=0.1f))return;
    dispatching=1;
    U shift=0;
    if(!sendClock(watch.host,turn,0,0,watch.cap,1,progress,&shift)){
        watch.through=turn;
        if(shift){watch.sent=turn;watch.shift=shift;}
    }
    dispatching=0;
}
static int afterNetwork(C5MLCall *event){
    (void)event;
    U thread=__atomic_load_n(&watch.thread,__ATOMIC_ACQUIRE);
    if(thread && thread==GetCurrentThreadId())backgroundTick(GetTickCount());
    return 0;
}
static void bound(U mask){groups=mask;}
__declspec(dllexport) const char *C5MLGroupName(U group,int ru){
    if(group!=ClockGroup && group!=FrameGroup)return 0;
    return ru?"Лимит хода в фоне":"Background turn limit";
}
// Stay compatible with a loader without shared subscriptions: the Lua
// timer remains usable, with no background observer on that version.
__declspec(dllexport) const C5MLHooksV2 *C5MLBindHooksV2(const C5MLHookServiceV2 *s){
    static C5MLHook hooks[2];
    static C5MLRule rules[2];
    static C5MLHooksV2 set={sizeof set,C5ML_SHARED_ABI,0,hooks,resetWatch,rules,bound};
    CivImage i;
    if(!s || s->size!=sizeof *s || s->abi!=C5ML_SHARED_ABI || !s->original ||
       !ciLoaded(&i,s->image))return 0;
    i.original=s->original;
    if(!initImage(&i))return 0;
    Observers o=observers(&i,&path);
    set.count=0;
    if(o.timer){
        rules[set.count]=(C5MLRule){C5ML_OBSERVE_BEFORE,0,0,ClockGroup};
        hooks[set.count++]=(C5MLHook){C5ML_VOID_WORD,(void **)(base+o.timer),(void *)(base+o.producer),progressEvent};
    }
    if(o.frame){
        rules[set.count]=(C5MLRule){C5ML_OBSERVE_AFTER,0,0,FrameGroup};
        hooks[set.count++]=(C5MLHook){C5ML_VOID_WORD,(void **)(base+o.frame),(void *)(base+o.update),afterNetwork};
    }
    return set.count?&set:0;
}
