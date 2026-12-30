#include "Layout.h"
#include "Hooks.h"
#define API __declspec(dllimport)
typedef struct lua_State VM;
API void lua_createtable(VM *,int,int);
API void lua_setfield(VM *,int,const char *);
API void lua_pushinteger(VM *,int);
API void lua_pushstring(VM *,const char *);
API void lua_pushcclosure(VM *,int (*)(VM *),int);
API int lua_tointeger(VM *,int);
API void *__stdcall GetModuleHandleW(const unsigned short *);
API U __stdcall GetTickCount(void);
API U __stdcall GetCurrentThreadId(void);
int _fltused=0;
static Path path;
static U base;
// Values only. Never dereference a saved session or player list. An InGame
// screen can disappear while the same host is still playing the same turn.
static struct {
    U room,people,host,turn,manual,shift,at,before,limit,background,pending,left;
} history;
static int initialized,available,dispatching;
static int valid(const void *p,U n){
    CivPage m;
    return (U)p>=65536 && VirtualQuery(p,&m,sizeof m)==sizeof m && m.state==0x1000 &&
        (m.protect&0xee)&&!(m.protect&0x100)&&n<=m.size&&(U)p-(U)m.base<=m.size-n;
}
static void *image(U fn){
    CivPage m;
    if(fn<65536||VirtualQuery((void *)fn,&m,sizeof m)!=sizeof m||m.type!=0x1000000||
       m.state!=0x1000||(m.protect&0x100)||!(m.protect&0xf0))return 0;
    return m.allocation;
}
static U readAt(U r){return *(const U *)(base+r);}
static int initImage(const CivImage *i){
    if(!initialized){
        base=i->origin;
        available=resolve(i,&path)&&
            ciReadable(i->bytes,path.manager,4)&&ciReadable(i->bytes,path.context,4)&&
            ciReadable(i->bytes,path.ended,16)&&ciReadable(i->bytes,path.count-4,36);
        initialized=1;
    }
    return available && base==i->origin;
}
static int init(void){
    if(initialized)return available;
    CivImage i;
    return ciLoaded(&i,GetModuleHandleW(0)) && initImage(&i);
}
static int roster(const U *p,U host){
    // The host is a recipient even when every opponent is AI.
    return host<64&&p[1]==host&&p[2]==host&&p[9]>=1&&p[9]<=64;
}
static int sameRoom(const U *s,U host){
    return history.room==(U)s && history.people==s[8] && history.host==host;
}
static int currentHistory(U host,U turn){
    if(!history.room || history.turn!=turn || history.host!=host)return 0;
    const U *net=(const U *)readAt(path.manager);
    if(!valid(net,4))return 0;
    const U *s=(const U *)net[0];
    if(!valid(s,36) || s[0]!=base+path.session || !sameRoom(s,host))return 0;
    const U *people=(const U *)s[8];
    return valid(people,40) && roster(people,host);
}
static int turnState(VM *L){
    if(!currentHistory(lua_tointeger(L,1),lua_tointeger(L,2)))return 0;
    lua_pushinteger(L,history.manual);
    lua_pushinteger(L,history.shift);
    lua_pushinteger(L,history.before);
    lua_pushinteger(L,GetTickCount()-history.at);
    lua_pushinteger(L,history.limit);
    lua_pushinteger(L,history.background);
    lua_pushinteger(L,history.pending);
    lua_pushinteger(L,history.left);
    return 8;
}
static int confirmed(VM *L){
    if(currentHistory(lua_tointeger(L,1),lua_tointeger(L,2)))history.pending=0;
    return 0;
}
static const char *session(U host,U turn,U **out){
    U *net=(U *)readAt(path.manager);
    if(!valid(net,0x130))return "manager";
    if(net[74]!=net[75])return "missing";
    if(readAt(path.ai)!=turn)return "ai";
    if(readAt(path.ended)==turn)return "ended";
    U *s=(U *)net[0];
    if(!valid(s,0x85)||s[0]!=base+path.session||((CivByte *)s)[0x45])return "session";
    U *people=(U *)s[8];
    if(!valid(people,40)||!roster(people,host))return "roster";
    // The engine can leave turn slicing off when only the host is connected.
    U slicing=*(CivByte *)(base+path.count+5);
    if(slicing>1||(!slicing&&people[9]!=1))return "slicing";
    U fn=readAt(path.session+0x4c);
    void *owner=image(fn);
    if(!owner||(fn!=base+path.broadcast&&owner!=GetModuleHandleW(L"C5MLCatalog.dll")))return "broadcast";
    *out=s;
    return 0;
}
typedef void (__stdcall *Drop)(U *);
typedef U (__stdcall *Get)(U *);
typedef unsigned char (__stdcall *Flag)(U *);
typedef U *(__cdecl *Game)(U **);
typedef U *(__stdcall *Query)(U *);
typedef void (__stdcall *Clock)(U *,float *,float *);
typedef U *(__thiscall *Build)(U *,float,float);
typedef void (__thiscall *Broadcast)(U *,U *,U);
static U *methods(U *obj,U last){
    U *v=valid(obj,4)?(U *)obj[0]:0;
    return valid(v,(last+1)*4)&&image(v[1])?v:0;
}
// Win32 SDK ICvGameContext1::GetPreGame and ICvPreGame1::endTurnTimerLength.
// The core sets this value immediately before reporting timer progress.
static U duration(void){
    typedef U *(__cdecl *Context)(void);
    U get=readAt(path.context);
    if(!image(get))return 0;
    U *context=((Context)get)(),*v=methods(context,7);
    if(!v)return 0;
    U *pre=image(v[7])?((Query)v[7])(context):0;
    ((Drop)v[1])(context);
    U *pg=methods(pre,26);
    if(!pg)return 0;
    typedef float (__stdcall *Length)(U *);
    float length=image(pg[26])?((Length)pg[26])(pre):0;
    ((Drop)pg[1])(pre);
    return length>=1 && length<=86400 && (float)(U)length==length?(U)length:0;
}
static const char *clocks(U host,U turn,float *player,float *world,U *limit){
    if(!image(readAt(path.context)))return "context";
    U *game=0;
    ((Game)(base+path.game))(&game);
    U *v=methods(game,51);
    if(!v)return "game";
    const char *error=0;
    if(!image(v[3])||!image(v[5])||!image(v[18])||!image(v[49])||!image(v[51]))error="interface";
    else if(((Get)v[3])(game)!=host||((Get)v[5])(game)!=turn||!((Get)v[18])(game))error="turn";
    else if(!((Flag)v[49])(game))error="offline";
    else if(((Flag)v[51])(game))error="paused";
    else{
        U *g=((Query)(base+path.game2))(game);
        U *q=methods(g,83);
        if(!q||!image(q[83]))error="clock";
        else{
            ((Clock)q[83])(g,player,world);
            if(limit)*limit=duration();
        }
        if(q)((Drop)q[1])(g);
    }
    ((Drop)v[1])(game);
    return error;
}
// Event progress includes any pause adjustment. Require a live match with
// GameCore rather than using a timestamp from the previous turn or a pause.
static int plan(U limit,U elapsedMs,U left,U automatic,float *player,float *world){
    if(limit<16||limit>86400||left<(automatic?30u:15u)||left>=limit||elapsedMs>=limit*1000||
       !(*player>=0&&*player<=86400&&*world>0&&*world<=86400))return 0;
    float elapsed=elapsedMs*0.001f;
    if(*world>elapsed+0.75f||*world<elapsed-0.75f)return 0;
    if(automatic>1||(automatic&&(*world>3||elapsedMs>3000)))return 0;
    if(left<30&&(*world<15||elapsedMs<15000))return 0;
    float add=(float)(limit-left)-(automatic?0:*world);
    if(add<0.25f)return 0;
    *player+=add;*world+=add;
    return 1;
}
static int minimized(void);
// Background and UI share the same validation, dispatch and cooldown.
static const char *sendClock(U host,U turn,U limit,U elapsedMs,U left,U automatic,float progress,U *shift){
    U now=GetTickCount();
    if(!init())return "layout";
    if(turn>=0x7fffffffu||!turn)return "turn";
    U *s=0,*current=0;
    const char *error=session(host,turn,&s);
    if(error)return error;
    int same=sameRoom(s,host) && history.turn==turn;
    if(same){
        if(history.manual)return "used";
        if(automatic)return "cooldown";
        if(history.pending)return "pending";
        if(left<30 && now-history.at<2500)return "cooldown";
    }
    float player=0,world=0;
    error=clocks(host,turn,&player,&world,shift?&limit:0);
    if(error)return error;
    if(shift){
        if(!limit || !(progress>0 && progress<1))return "timing";
        elapsedMs=(U)(progress*(float)limit*1000.0f+0.5f);
        if(limit<=left && world>0 && world<=3 && elapsedMs<=3000 &&
           world>=progress*limit-0.75f && world<=progress*limit+0.75f)return 0;
    }
    if(same && (elapsedMs<history.shift*1000 || world<(float)history.shift))return "pending";
    if(same && left<30 && (elapsedMs<history.shift*1000+15000 ||
       world<(float)history.shift+15))return "early";
    float before=world;
    if(!plan(limit,elapsedMs,left,automatic,&player,&world))return "timing";
    U msg[14]={0};
    if(((Build)(base+path.create))(msg,player,world)!=msg||msg[0]!=base+path.table||
       msg[4]!=0xa0||((CivByte *)msg)[4]!=1||ciWord((CivByte *)&player)!=msg[12]||
       ciWord((CivByte *)&world)!=msg[13])return "message";
    error=session(host,turn,&current);
    if(error)return error;
    if(current!=s)return "changed";
    // The host can switch modes while the game clocks are being read.
    if(shift && !minimized())return "restored";
    if(automatic && !shift && minimized())return "minimized";
    // The game's broadcast includes loopback. Do not separately advance
    // the local clock or touch the completion flags.
    history.room=(U)s;history.people=s[8];history.host=host;history.turn=turn;
    history.manual=!automatic;
    history.shift=automatic?limit-left:(same?history.shift:0);
    history.before=(U)(before*1000.0f+0.5f);
    history.limit=limit;history.left=left;history.background=shift!=0;
    history.at=GetTickCount();history.pending=!shift;
    if(shift)*shift=limit-left;
    ((Broadcast)readAt(path.session+0x4c))(s,msg,1);
    return 0;
}
#include "Background.h"
static const char *sendLimit(U host,U turn,U limit,U elapsedMs,U left,U automatic){
    if(automatic && watch.thread && turn<=watch.through)return "cooldown";
    if(automatic && watch.thread && minimized())return "minimized";
    U started=GetTickCount();
    const char *error=sendClock(host,turn,limit,elapsedMs,left,automatic,0,0);
    if(automatic && watch.thread)recordAttempt(turn,0,started,error);
    if(!error && watch.thread)watch.through=turn;
    return error;
}
static int status(VM *L){lua_pushinteger(L,init());return 1;}
static int sendTime(VM *L){
    const char *error="busy";
    if(!dispatching){
        dispatching=1;
        error=sendLimit(lua_tointeger(L,1),lua_tointeger(L,2),lua_tointeger(L,3),
            lua_tointeger(L,4),lua_tointeger(L,5),lua_tointeger(L,6));
        dispatching=0;
    }
    lua_pushinteger(L,!error);
    if(error){lua_pushstring(L,error);return 2;}
    return 1;
}
static int idle(VM *L){lua_pushinteger(L,!dispatching);return 1;}
__declspec(dllexport) int luaopen_Civ5HostTimer(VM *L){
    lua_createtable(L,0,8);
    lua_pushcclosure(L,turnState,0);lua_setfield(L,-2,"TurnState");
    lua_pushcclosure(L,confirmed,0);lua_setfield(L,-2,"Confirmed");
    lua_pushcclosure(L,finishTurn,0);lua_setfield(L,-2,"FinishTurn");
    lua_pushcclosure(L,configure,0);lua_setfield(L,-2,"SetCap");
    lua_pushcclosure(L,heartbeat,0);lua_setfield(L,-2,"Heartbeat");
    lua_pushcclosure(L,status,0);lua_setfield(L,-2,"Available");
    lua_pushcclosure(L,sendTime,0);lua_setfield(L,-2,"Shorten");
    lua_pushcclosure(L,idle,0);lua_setfield(L,-2,"C5MLCanToggle");
    return 1;
}
