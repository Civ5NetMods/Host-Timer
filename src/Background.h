#pragma once
// Only the timer producer may run on a different thread. It publishes
// a float by value, never a borrowed object or a Lua reference.
static U sampleBits;
#ifndef HOST_TIMER_WINDOW_TEST
API void *__stdcall GetActiveWindow(void);
API U __stdcall GetWindowThreadProcessId(void *,U *);
API int __stdcall IsIconic(void *);
#endif
enum {ClockGroup=1,FrameGroup=2,AllGroups=(1u<<ClockGroup)|(1u<<FrameGroup)};
static U groups;
static struct {
    U thread,host,cap,selected,current,through,heartbeat,uiGap,sent,shift;
    void *window;
} watch;
// Capture the host's own window during the limit selection. A focus switch
// or a long gap between UI frames does not imply minimization.
static int minimized(void){
    return watch.window && IsIconic(watch.window) &&
        GetWindowThreadProcessId(watch.window,0)==watch.thread;
}
// Temporary local diagnostics. Never call Lua or write files in the network hook.
typedef struct {U turn,background,gap,cost;const char *result;} Attempt;
static Attempt trace[32];
static U head,tail;
static void recordAttempt(U turn,U background,U started,const char *error){
    trace[head++%32]=(Attempt){turn,background,background?started-watch.heartbeat:watch.uiGap,
        GetTickCount()-started,error?error:"sent"};
    if(head-tail>32)tail=head-32;
}
static void resetWatch(void){
    __atomic_store_n(&watch.thread,0,__ATOMIC_RELEASE);
    watch.window=0;
    head=tail=0;
    watch.host=watch.cap=watch.through=0;
    watch.selected=watch.current=0;
    watch.heartbeat=watch.uiGap=watch.sent=watch.shift=0;
    __atomic_store_n(&sampleBits,0,__ATOMIC_RELEASE);
}
static void setCap(U id,U turn,U cap,U current,U now){
    if((groups&AllGroups)!=AllGroups || id>=64 || turn>=0x7fffffffu ||
       (!cap && !current) || (cap && (cap<30 || cap>999)) ||
       (current && (current<30 || current>999 || !turn))){resetWatch();return;}
    U thread=GetCurrentThreadId();
    int keep=watch.thread==thread && watch.host==id &&
             GetWindowThreadProcessId(watch.window,0)==thread;
    void *window=keep?watch.window:GetActiveWindow();
    if(!keep)resetWatch();
    if(!window || GetWindowThreadProcessId(window,0)!=thread)return;
    watch.window=window;
    watch.host=id;watch.cap=cap;watch.selected=turn;watch.current=current;
    U through=current?turn-1:turn;
    if(watch.through<through)watch.through=through;
    watch.heartbeat=now;
    __atomic_store_n(&watch.thread,thread,__ATOMIC_RELEASE);
}
static int configure(VM *L){
    setCap(lua_tointeger(L,1),lua_tointeger(L,2),lua_tointeger(L,3),lua_tointeger(L,4),GetTickCount());
    lua_pushinteger(L,watch.thread!=0);
    return 1;
}
static void finishCap(U host,U turn){
    if(watch.thread && watch.host==host && turn<0x7fffffffu && turn>watch.through)
        watch.through=turn;
}
static int finishTurn(VM *L){
    finishCap(lua_tointeger(L,1),lua_tointeger(L,2));
    return 0;
}
static int heartbeat(VM *L){
    U turn=lua_tointeger(L,1);
    U now=GetTickCount();
    watch.uiGap=now-watch.heartbeat;
    watch.heartbeat=now;
    lua_pushinteger(L,watch.sent==turn?watch.shift:0);
    lua_pushinteger(L,minimized());
    if(head==tail)return 2;
    Attempt a=trace[tail++%32];
    lua_pushinteger(L,a.turn);
    lua_pushstring(L,a.background?"minimized":"ui");
    lua_pushinteger(L,a.gap);
    lua_pushinteger(L,a.cost);
    lua_pushstring(L,a.result);
    return 7;
}
static int progressEvent(C5MLCall *event){
    __atomic_store_n(&sampleBits,event->args[0],__ATOMIC_RELEASE);
    return 0;
}
static void backgroundTick(U now){
    U bits=__atomic_exchange_n(&sampleBits,0,__ATOMIC_ACQ_REL);
    if(!bits || (!watch.cap && !watch.current) || dispatching)return;
    float progress;
    __builtin_memcpy(&progress,&bits,sizeof progress);
    // A turn longer than the minimum cap is already past the three-second
    // window at >10% progress. Avoid querying GameCore for the rest of it.
    if(!(progress>0 && progress<=0.1f) || !minimized())return;
    U turn=readAt(path.ai);
    if(turn<=watch.through || turn>=0x7fffffffu)return;
    U cap=turn==watch.selected?watch.current:watch.cap;
    if(!cap)return;
    // Do not race an unconfirmed UI command across a turn boundary.
    if(history.pending && history.turn>=watch.selected && currentHistory(watch.host,history.turn))return;
    dispatching=1;
    U shift=0;
    const char *error=sendClock(watch.host,turn,0,0,cap,1,progress,&shift);
    recordAttempt(turn,1,now,!error&&!shift?"short":error);
    if(!error){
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
