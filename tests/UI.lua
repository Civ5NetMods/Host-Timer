local input={kind="InGame",entry={enabled=true,state="ready"}}
PopupPriority={__Civ5ModLoader_12b7b28e_4384_4337_bdca_855387c8b75e_attach=input}
local isHost,gameTurn,length,update,timer,ready=false,1,180,nil,nil,1
local options={GAMEOPTION_END_TURN_TIMER_ENABLED=1,GAMEOPTION_SIMULTANEOUS_TURNS=1}
local sends,messages,alerts,blocked={},{},{}
local fixedSeconds=180
input.entry.module={
    Available=function() return ready end,
    Shorten=function(id,t,l,e,s,auto)
        assert(id==0 and t==gameTurn and l==length and e>0 and s>=15)
        assert((auto==1 and s>=30) or (auto==0 and (s>=30 or e>=15000)))
        if blocked then return 0,blocked end
        sends[#sends+1]={turn=t,elapsed=e,left=s}
        return 1
    end
}
Game={GetGameTurn=function()return gameTurn end,GetActivePlayer=function()return 0 end,
    GetElapsedGameTurns=function()return gameTurn end,IsNetworkMultiPlayer=function()return true end}
Players={[0]={IsSimultaneousTurns=function()return true end}}
Matchmaking={IsHost=function()return isHost end}
PreGame={GetGameOption=function(n)return options[n] or 0 end,GetPitbossTurnTime=function()return fixedSeconds end}
Network={SendChat=function(s)
    assert(s:match("^%[COLOR:141:210:161:255%]Host Timer • .+%[ENDCOLOR%]$") and #s<=255)
    messages[#messages+1]=s
end}
Events={GameplayAlertMessage=function(s)assert(s:match("^Host Timer • "));alerts[#alerts+1]=s end,
    EndTurnTimerUpdate={Add=function(f)assert(not timer);timer=f end,
                        Remove=function(f)assert(timer==f);timer=nil end}}
function getEndTurnTimerLength()return length end
local queueHeight,clockWidth,clockHeight,screenWidth=64,96,44,1920
local queue={IsHidden=function()return queueHeight==0 end,GetSizeY=function()return queueHeight end}
local world={}
local stack={parent=world}
local clock={parent=stack,GetSizeX=function()return clockWidth end,GetSizeY=function()return clockHeight end}
local lookup=true
local countdown={SetText=function(self,text)self.text=text end}
local dial={SetPercents=function(self,a,b)assert(a==b);self.fraction=a end}
ContextPtr={SetUpdate=function(_,f)update=f end,ClearUpdate=function()update=nil end,
    LookUpControl=function(_,path)
        if not lookup then return nil end
        if path=="/InGame/WorldView/MPTurnPanel/TurnQueueGrid" then return queue end
        if path=="/InGame/WorldView/MPTurnPanel/TurnTimeRoot" then return clock end
        if path=="/InGame/WorldView/MPTurnPanel/TimerCountDown" then return countdown end
        if path=="/InGame/WorldView/MPTurnPanel/EndTurnTimeMeter" then return dial end
    end}
UIManager={GetScreenSizeVal=function()return screenWidth,768 end}
GameDefines={MAX_MAJOR_CIVS=22,BARBARIAN_PLAYER=63}
for i=0,5 do
    Players[i]=Players[i] or {}
    Players[i].IsAlive=function()return true end
end
Players[63]={IsAlive=function()return true end}
local language='ru_RU'
Locale={GetCurrentLanguage=function()return language end}
Mouse={eLClick=1}
Controls={}
for _,id in ipairs({-- IDS
}) do
    Controls[id]={
        SetHide=function(self,b)self.hidden=b end,SetAlpha=function(self,x)self.alpha=x end,
        GetSizeX=function()return 80 end,GetSizeY=function()return 32 end,
        SetOffsetVal=function(self,x,y)self.x=x;self.y=y end,
        RegisterCallback=function(self,k,f)assert(k==1);self.click=f end,
        SetText=function(self,s)self.text=s end,GetText=function(self)return self.text end,
        SetDisabled=function(self,b)self.disabled=b end, SetToolTipString=function()end
    }
end
local diagnostics={}
local function attach()
local function print(text) diagnostics[#diagnostics+1]=text end
-- INSERT MODULE
end
attach()
local ev=input.events
local c=Controls
c.TimerLayer.parent=c.TimerHome
c.Open.parent,c.Panel.parent=c.TimerLayer,c.TimerLayer
function c.TimerLayer:ChangeParent(parent)
    if parent==c.TimerHome then assert(c.Open.hidden and c.Panel.hidden) end
    assert(parent==clock or parent==c.TimerHome)
    self.parent=parent
end
local function visible(control)
    while control do
        if control.hidden then return false end
        control=control.parent
    end
    return true
end
ev.loaded()
assert(not timer and c.Open.hidden and c.TimerLayer.parent==c.TimerHome)
isHost=true;ready=0;ev.hostChanged();assert(not timer)
assert(#diagnostics==1 and diagnostics[1]:find("timer interface unavailable"))
diagnostics={}
ready=1;options.GAMEOPTION_DYNAMIC_TURNS=1;ev.loaded();assert(not timer)
options.GAMEOPTION_DYNAMIC_TURNS=0;ev.loaded()
assert(timer and update and not c.Open.hidden and c.OpenText.text=="Таймер")
assert(#diagnostics==0)
assert(c.TimerLayer.parent==clock)
c.Open.click()
for _,parent in ipairs({clock,stack,world}) do
    parent.hidden=true
    assert(not visible(c.Open) and not visible(c.Panel))
    parent.hidden=false
    assert(visible(c.Open) and visible(c.Panel))
end
c.Close.click()
local function checkLayout(rows,w,h)
    local y=rows+(rows>0 and 5 or 0)
    local base=c.TimerLayer.parent==clock and y or 0
    assert(base+c.Open.y>=y and c.Open.x-40>=math.max(50,w/2)+8)
    assert(math.abs(base+c.Open.y+16-(y+h/2))<=1)
    assert(base+c.Panel.y>=110 and c.Panel.y>=c.Open.y+32 and c.Panel.x==0)
end
checkLayout(64,96,44)
for _,rows in ipairs({32,64,128,192,0}) do
    queueHeight,clockWidth,clockHeight=rows,124,46
    update(1.1);checkLayout(rows,124,46)
end
lookup=false
ev.loaded()
assert(c.TimerLayer.parent==c.TimerHome)
for _,pair in ipairs({{1024,32},{1152,128},{1280,64},{1366,64},{1441,128},{1920,64},{2560,64}}) do
    screenWidth=pair[1];update(1.1);checkLayout(pair[2],100,40)
    assert(c.Open.x+40<=screenWidth/2-334)
end
lookup=true;queueHeight,clockWidth,clockHeight=64,96,44
update(1.1);checkLayout(64,96,44)
assert(c.TimerLayer.parent==clock)
assert(#sends==0 and #messages==0)
print("PASS timer position, wrapped rows, hidden queue, clock width and fallback at seven screen widths")
timer(40/180);update(0.1);c.Open.click()
assert(not c.Panel.hidden and c.Now.text and c.Future.text)
assert(c.Title.text=="Host Timer")
local function reject(input,expected)
    local sent,chat,notices=#sends,#messages,#alerts
    local setting=c.Setting.text
    c.Seconds:SetText(input)
    c.Apply.click()
    assert(c.Seconds:GetText()==expected and not c.Panel.hidden and c.Setting.text==setting)
    assert(#sends==sent and #messages==chat and #alerts==notices+1)
end
assert(c.Seconds:GetText()=="90")
for _,bad in ipairs({"","0","14","15","29","1000","1e2","abc","1.5"}) do reject(bad,"90") end
c.Now30.click()
assert(#sends==1 and sends[1].left==30 and #messages==0)
-- The confirmation can arrive after another second has ticked away.
timer(151.2/180);update(1.3);assert(#messages==1)
assert(messages[1]:find("Host Timer • Таймер текущего хода сокращён до 30 с[ENDCOLOR]",1,true))
c.Open.click();assert(c.Now15.alpha<1);c.Now15.click();assert(#sends==1 and alerts[#alerts]:find("уже сокращён"))
c.Cap90.click();assert(#messages==2 and #sends==1)
local function start(n)
    gameTurn=gameTurn+1;length=n;update(0.2);timer(0);update(0.2)
    timer(0.6/n);update(0.2)
end
start(70);assert(#sends==1)
world.hidden=true
start(180);assert(#sends==2 and sends[2].left==90)
assert(not visible(c.Open) and not visible(c.Panel))
timer(90/180);update(0.2)
world.hidden=false
assert(visible(c.Open) and not visible(c.Panel))
for i=1,20 do timer((90+i)/180);update(0.2) end
assert(#sends==2 and #messages==2)
c.Open.click();reject("0","90")
c.Seconds:SetText("85");c.Apply.click();start(110);assert(sends[3].left==85)
timer(25/110);update(0.2)
c.Open.click();assert(c.Seconds:GetText()=="85");reject("14","85")
c.Clear.click();start(200);assert(#sends==3)
c.Open.click();reject("","90");c.Close.click()
c.Open.click();gameTurn=gameTurn+1;c.Now60.click();assert(#sends==3)
update(0.2);assert(c.Panel.hidden)
timer(0.3);update(0.2);c.Open.click();c.Now15.click();assert(#sends==4)
update(4.5);assert(c.Open.hidden and #alerts>0)
isHost=false;ev.hostChanged();assert(not timer and not update and c.Open.hidden)
assert(c.TimerLayer.parent==c.TimerHome)
isHost=true;ev.hostChanged();start(180);assert(#sends==4)
c.Open.click();c.Cap120.click();c.Open.click();reject("0","120")
for _,value in ipairs({"30","999"}) do
    c.Seconds:SetText(value);c.Apply.click();assert(c.Panel.hidden)
    c.Open.click();assert(c.Seconds:GetText()==value);reject("",value)
end
print("PASS invalid seconds restore default, preset and custom values without changing timer or chat")
ev.unload();assert(not timer and not update and c.Open.hidden)
assert(c.TimerLayer.parent==c.TimerHome)
print("PASS shared clock layer, inherited hiding, background cap, detach and fallback")
gameTurn=0;length=180;ev.loaded();timer(20/180);update(0.2)
c.Open.click();assert(c.Now30.alpha<1 and c.Opening.hidden);c.Cap90.click();assert(#sends==4)
start(180);assert(#sends==5 and sends[5].turn==1 and sends[5].left==90)
timer(90.6/180);update(0.2)
update(3.2);c.Open.click();assert(c.Now30.alpha<1)
timer(104.9/180);update(0.2);c.Now15.click()
assert(c.Now15.alpha<1 and c.Now30.alpha==1 and #sends==5 and alerts[#alerts]:find("через 1 с"))
timer(105/180);update(0.2);assert(c.Now30.alpha==1);c.Now30.click()
assert(#sends==6 and sends[6].turn==1 and sends[6].left==30)
timer(150/180);update(0.2);assert(not c.Open.hidden)
ev.unload()
print("PASS turn zero keeps its timer, turn one accepts a cap and manual reduction")
diagnostics={}
gameTurn=1;length=43;ev.loaded();timer(4/43);update(0.2)
c.Open.click();c.Seconds:SetText("30");c.Apply.click()
local chat=#messages
start(43);assert(#sends==7 and sends[7].left==30)
timer(13.8/43);update(0.2);assert(#messages==chat and not c.Open.hidden)
assert(#diagnostics==0)
blocked="paused";local notices=#alerts
start(43);assert(#alerts==notices)
timer(2.6/43);update(0.2);timer(2.9/43);update(0.2)
assert(#alerts==notices+1 and alerts[#alerts]:find("на паузе") and #messages==chat)
assert(#diagnostics==1 and diagnostics[1]:find("limit skipped: paused"))
timer(16/43);update(0.2);c.Open.click();c.Now15.click()
assert(#alerts==notices+2 and alerts[#alerts]:find("на паузе") and #sends==7)
assert(#diagnostics==1)
blocked=nil;gameTurn=gameTurn+1;update(0.2)
timer(42.8/43);update(0.2)
assert(#sends==7 and #alerts==notices+2)
timer(0);update(0.2);timer(0.6/43);update(0.2)
assert(#sends==8 and sends[8].left==30)
timer(13.9/43);update(0.2);assert(not c.Open.hidden and #messages==chat)
gameTurn=gameTurn+1;update(0.2)
for i=1,20 do timer((4+i*0.2)/43);update(0.2) end
assert(#sends==8 and #alerts==notices+3 and #messages==chat)
ev.unload()
print("PASS 43-second turn, cap, one local skip notice, manual rejection and recovery next turn")
gameTurn=3;length=43;ev.loaded()
assert(c.ClearText.text=="Сбросить лимиты")
c.Open.click();c.Seconds:SetText("30");c.Apply.click()
local function tick(elapsed)
    countdown.text="stock";dial.fraction=elapsed/length
    timer(elapsed/length)
end
tick(0.01);update(0.2);assert(countdown.text=="stock" and #sends==8)
gameTurn=4;tick(0);update(0.001)
assert(countdown.text=="30s" and #sends==8)
tick(0.016);update(0.016)
assert(countdown.text=="30s" and math.abs(dial.fraction-13.016/43)<0.00001)
assert(#sends==9 and sends[9].elapsed==16 and sends[9].left==30)
tick(0.032);update(0.016);assert(countdown.text=="30s" and #sends==9)
tick(13.05);update(0.12);assert(countdown.text=="stock" and not c.Open.hidden)
gameTurn=5;tick(0.015);update(0.015)
assert(countdown.text=="30s" and #sends==10 and sends[10].turn==5)
tick(13.1);update(0.12)
c.Open.click();c.Cap90.click();length=120
gameTurn=6;tick(0.012);update(0.012)
assert(countdown.text=="1m 30s" and #sends==11)
tick(30.1);update(0.12)
gameTurn=7;length=43;tick(0.015);update(0.015)
assert(countdown.text=="stock" and #sends==11)
gameTurn=8;length=120;lookup=false;tick(0.015);update(0.015)
assert(countdown.text=="stock" and #sends==12)
tick(30.1);update(0.12);lookup=true
c.Open.click();c.Clear.click();gameTurn=9;tick(0.015);update(0.2)
assert(countdown.text=="stock" and #sends==12)
ev.unload()
print("PASS first timer frame, zero held, two capped turns, native confirmation, short turn, no HUD and reset")
fixedSeconds=0;gameTurn=0;length=120;ev.loaded()
local previous=#messages
for turn=0,20 do
    gameTurn=turn;tick(18);update(0.2);c.Open.click()
    assert(not c.Opening.hidden and c.OpeningText.text:find("21%-го") and c.Seconds.hidden)
    assert(c.Now15.disabled and c.Apply.disabled and c.Clear.disabled and c.Cap60.disabled)
    c.Now15.click();c.Cap90.click();c.Seconds:SetText("60");c.Apply.click()
    assert(#messages==previous and #sends==12 and alerts[#alerts]:find("21%-го"))
    c.Close.click()
end
gameTurn=21;tick(14.98);update(0.2);c.Open.click()
assert(c.Opening.hidden and not c.Seconds.hidden and not c.Apply.disabled)
c.Now15.click();assert(#sends==12 and alerts[#alerts]:find("через 1 с"))
tick(15);update(0.2);c.Now30.click()
assert(#sends==13 and #messages==previous)
tick(90.1);update(0.2);c.Open.click();c.Now15.click()
assert(#sends==13 and #messages==previous+1 and alerts[#alerts]:find("уже сокращён"))
c.Cap60.click();start(120);tick(60.7);update(0.2)
assert(#sends==14 and sends[14].turn==22)
c.Open.click();c.Clear.click();c.Open.click();tick(74.9);update(0.2);c.Now15.click()
assert(#sends==14 and alerts[#alerts]:find("через 1 с"))
tick(75);update(0.2);c.Now15.click();assert(#sends==15 and sends[15].left==15)
tick(105.1);update(0.2);ev.unload()
print("PASS dynamic turns 0-20 locked, turn 21 manual, once per turn, cap offset survives reset and host-only notices")
for _,fixed in ipairs({0,180}) do
    fixedSeconds=fixed;gameTurn=fixed==0 and 21 or 1;length=180;ev.loaded()
    for _,left in ipairs({30,60,90}) do
        local before=#sends
        tick(0.016);update(0.016);c.Open.click()
        assert(c.Now15.alpha<1 and c.Now30.alpha==1 and c.Now60.alpha==1 and c.Now90.alpha==1)
        c.Now15.click();assert(#sends==before and alerts[#alerts]:find("Оставить 15 с"))
        c["Now"..left].click();assert(#sends==before+1 and sends[#sends].left==left)
        tick(180-left+0.1);update(0.2);c.Open.click();c.Now15.click()
        assert(#sends==before+1 and alerts[#alerts]:find("уже сокращён"))
        c.Close.click();gameTurn=gameTurn+1
    end
    tick(10);update(0.2);c.Open.click();c.Cap120.click()
    start(180);local before=#sends
    c.Open.click();c.Now90.click();assert(#sends==before and alerts[#alerts]:find("ещё применяет"))
    tick(60.75);update(0.2);c.Now15.click();assert(#sends==before)
    c.Now90.click();assert(#sends==before+1 and sends[#sends].left==90)
    ev.unload()
end
fixedSeconds=0
print("PASS immediate 30/60/90, 15 blocked, follow-up after confirmed cap, both timer modes")
-- Turn 66: set a future cap, then manually shorten only this turn.
gameTurn=66;length=139;ev.loaded()
local previous=#sends
tick(4);update(0.2);c.Open.click();c.Cap90.click()
tick(38);update(0.2);c.Open.click();c.Now30.click()
assert(#sends==previous+1 and sends[#sends].left==30)
tick(109.1);update(0.2)
assert(messages[#messages]:find("Таймер текущего хода сокращён до 30 с",1,true))
local announced=#messages
start(139);assert(#sends==previous+2 and sends[#sends].left==90)
tick(49.8);update(0.2)
-- Foreground updates resume late on turns 68 and 70.
for i,delay in ipairs({9.9,17.9}) do
    local sent=#sends
    gameTurn=gameTurn+1
    for j=0,17 do tick(delay+0.2*j);update(0.2) end
    assert(#sends==sent and c.OpenText.text=="90 с")
    start(142);assert(#sends==sent+1 and sends[#sends].left==90)
    tick(52.8);update(0.2)
end
assert(#messages==announced)
ev.unload()
print("PASS manual 30 s preserves the 90 s cap through late turns 68 and 70")
-- Shared hooks are available. No Lua update runs during the background
-- turns, then the native observer hands the current turn's offset to Lua.
local armed,applied,shift,iconic
local backgroundAge=100
function input.entry.module.TurnState(id,t)
    if applied==t then return 0,shift,100,backgroundAge,length,1,0 end
end
function input.entry.module.SetCap(id,t,value)
    assert(id==0 and (value==0 or t==gameTurn))
    armed,applied,shift=value,nil,nil
    return value==0 and 0 or 1
end
function input.entry.module.Heartbeat(t)
    assert(armed and armed>0 and t==gameTurn)
    return t==applied and shift or 0,iconic and 1 or 0
end
gameTurn=66;length=139;ev.loaded();tick(4);update(0.2)
c.Open.click();c.Cap90.click();assert(armed==90)
tick(38);update(0.2);c.Open.click();c.Now30.click()
tick(109.1);update(0.2);assert(armed==90)
local sent,chatBefore,noticeBefore=#sends,#messages,#alerts
gameTurn=67;length=142;iconic=true
tick(0.1);update(0.2);tick(0.4);update(0.2)
assert(#sends==sent)
iconic=false;applied=67;shift=52
tick(0.45);update(0.12);tick(0.48)
assert(countdown.text=="1m 30s" and #sends==sent)
tick(52.55);update(0.12)
assert(countdown.text=="stock" and #sends==sent)
for _,t in ipairs({68,70}) do
    gameTurn=t;length=142;applied=t;shift=52
    tick(0.2);update(0.2) -- a queued sample preceding local delivery
    tick(0.216);assert(countdown.text=="1m 30s")
    tick(0.555);assert(countdown.text=="1m 30s")
    c.Open.click();c.Now30.click()
    assert(#sends==sent and #alerts==noticeBefore+1 and alerts[#alerts]:find("ещё применяет"))
    noticeBefore=#alerts
    backgroundAge=9900;tick(shift+10);update(0.2);assert(c.Now15.alpha<1)
    backgroundAge=100
    tick(shift+17.9);update(0.2);assert(c.Now15.alpha==1)
    for i=1,20 do tick(shift+18+i*0.2);update(0.2) end
    assert(#sends==sent and #messages==chatBefore and #alerts==noticeBefore)
    c.Close.click()
end
c.Open.click();c.Now30.click();assert(#sends==sent+1)
applied=nil -- the current native record now belongs to the manual send
tick(112.2);update(0.2);start(142)
assert(#sends==sent+2 and sends[#sends].left==90)
tick(52.75);update(0.2);c.Open.click();c.Clear.click()
assert(armed==0)
c.Open.click();c.Cap120.click();assert(armed==120)
isHost=false;ev.hostChanged();assert(armed==0 and not timer and not update)
isHost=true;ev.loaded();c.Open.click();c.Cap60.click();ev.unload();assert(armed==0)
print("PASS background handoff, no replay, real 15 s gate, manual cut, foreground cap, reset and migration")
gameTurn=80;length=121;ev.loaded();c.Open.click();c.Cap90.click()
local previousSends=#sends
gameTurn=81;blocked="ai"
tick(0.01);update(0.02);tick(0.44);assert(countdown.text=="1m 30s")
blocked=nil;update(0.43);tick(0.555)
assert(countdown.text=="1m 30s" and #sends==previousSends+1)
tick(31.62);update(0.12);assert(countdown.text=="stock")
gameTurn=82;applied=82;shift=31
tick(0.1);update(0.12);tick(0.116);assert(countdown.text=="1m 30s")
tick(31.161);update(0.12);assert(countdown.text=="stock" and #sends==previousSends+1)
gameTurn=83;applied=83;tick(0.1);update(0.2)
tick(3.1);assert(countdown.text=="stock")
update(4.1);tick(0.2);assert(countdown.text=="stock" and #sends==previousSends+1)
gameTurn=84;length=91;tick(0.1);update(0.2);tick(1.15)
assert(countdown.text=="stock" and #sends==previousSends+2)
ev.unload()
print("PASS UI delay, minimized-only routing, clock handoff, timeout and one-second adjustment")
-- Keep a session record outside the InGame context, as the DLL does.
local api=input.entry.module
local saved,finished,selected
local originalShorten=api.Shorten
function api.TurnState(id,t)
    if saved and saved.turn==t then
        return saved.manual,saved.shift,saved.before,saved.age,length,saved.bg,saved.pending,saved.left
    end
end
function api.Confirmed(id,t)
    assert(saved and saved.turn==t and saved.pending==1)
    saved.pending=0
end
function api.SetCap(id,t,value,current)
    armed,selected=value,current
    return (value>0 or (current or 0)>0) and 1 or 0
end
function api.FinishTurn(id,t) assert(id==0 and t==gameTurn);finished=t end
function api.Heartbeat(t)
    return (saved and saved.turn==t and saved.bg==1) and saved.shift or 0,0
end
function api.Shorten(id,t,l,e,s,auto)
    local ok,reason=originalShorten(id,t,l,e,s,auto)
    if ok==1 then
        local shift=auto==1 and l-s or (saved and saved.turn==t and saved.shift or 0)
        saved={turn=t,manual=1-auto,shift=shift,before=e,age=0,bg=0,pending=1,left=s}
    end
    return ok,reason
end
local function reload()
    ev.unload();attach();ev=input.events;ev.loaded()
end
local function auditStart()
    fixedSeconds=180;gameTurn=100;length=180;blocked=nil
    saved,finished=nil,nil
    ev.loaded();c.Open.click();c.Cap90.click()
    gameTurn=101
end
for _,delay in ipairs({2.8,3.2,5}) do
    auditStart()
    local n,logSize=#sends,#diagnostics
    tick(0.2);update(0.2);assert(#sends==n+1)
    saved.age=delay*1000
    tick(90.2+delay);update(delay)
    assert(not c.Open.hidden and saved.pending==0 and #diagnostics==logSize)
    gameTurn=102;tick(0.25);update(0.25)
    assert(#sends==n+2 and sends[#sends].left==90)
    ev.unload()
end
auditStart()
gameTurn=100;tick(10);update(0.2)
local n,m=#sends,#messages
c.Open.click();c.Now90.click();update(3.2)
saved.age=3300;tick(93.3);update(0.1)
assert(saved.pending==0 and #messages==m+1 and not c.Open.hidden)
reload();tick(93.6);update(0.2);c.Open.click();c.Now30.click()
assert(#sends==n+1 and alerts[#alerts]:find("уже сокращён"))
saved=nil;reload();tick(93.6);update(0.2);c.Open.click();c.Now30.click()
assert(#sends==n+2)
ev.unload()
print("PASS delayed automatic and manual confirmations, same turn reload and different session")
for _,clear in ipairs({false,true}) do
    auditStart();n=#sends
    blocked="ai";tick(0.2);update(0.2);tick(0.75);update(0.55)
    c.Open.click()
    if clear then c.Clear.click() else c.Cap60.click() end
    assert(selected==90 and armed==(clear and 0 or 60))
    blocked=nil;tick(0.9);update(0.15)
    assert(#sends==n+1 and sends[#sends].left==90)
    tick(0.95);assert(countdown.text=="1m 30s")
    saved.age=200;tick(91.1);update(0.2)
    gameTurn=102;tick(0.2);update(0.2)
    assert(#sends==n+(clear and 1 or 2) and (clear or sends[#sends].left==60))
    ev.unload()
end
auditStart();n=#sends;tick(0.2);update(0.2)
c.Open.click();c.Cap60.click();tick(0.4)
assert(countdown.text=="1m 30s" and #sends==n+1)
saved.age=300;tick(90.5);update(0.3);reload()
tick(93.6);update(0.2);c.Open.click();c.Now15.click()
assert(#sends==n+1 and alerts[#alerts]:find("через 12 с"))
tick(105);update(0.2);c.Now15.click();assert(#sends==n+2)
ev.unload()
auditStart();n=#sends;tick(0.2);update(0.2)
reload();saved.age=3300;tick(93.5);update(0.2)
assert(saved.pending==0 and #sends==n+1)
ev.unload()
auditStart();n=#sends;tick(0.2);update(0.2)
gameTurn=102;tick(0.2);update(0.2)
assert(#sends==n+1 and c.Open.hidden and armed==0)
ev.unload()
print("PASS immutable current cap, preview, reset, real seconds after reload, unresolved turn boundary")
auditStart();n=#sends;blocked="missing";tick(2.4);update(0.2);tick(2.6);update(0.2)
assert(finished==101 and #sends==n)
blocked=nil
saved={turn=101,manual=0,shift=90,before=2750,age=350,bg=1,pending=0}
tick(93.1);update(0.5);update(2.8);tick(96.1);update(0.2)
c.Open.click();c.Now15.click();assert(#sends==n and alerts[#alerts]:find("через 9 с"))
ev.unload()
auditStart();length=91
saved={turn=101,manual=0,shift=1,before=100,age=1100,bg=1,pending=0}
local logSize=#diagnostics
tick(1.2);update(1.2);assert(#diagnostics==logSize)
c.Open.click();assert(c.Now30.alpha<1)
saved.age=1200;tick(2.3);update(0.2)
assert(#diagnostics==logSize and c.Now30.alpha==1)
ev.unload()
print("PASS final skip, background result after skip and one-second natural countdown")
api.Shorten=originalShorten
api.TurnState,api.Confirmed,api.FinishTurn,api.Heartbeat,api.SetCap=nil,nil,nil,nil,nil
fixedSeconds=0
language="en_US";attach();ev=input.events
gameTurn=20;length=142;ev.loaded();c.Open.click()
assert(c.Title.text=="Host Timer")
assert(c.OpeningText.text:find("turn 21") and alerts[#alerts]:find("turn 21"))
gameTurn=21;tick(8);update(0.2);c.Open.click();c.Now15.click()
assert(alerts[#alerts]:find("Wait 7 s"))
reject("29","90");assert(alerts[#alerts]:find("30 to 999"))
c.Cap60.click();assert(messages[#messages]:find("Host Timer • Next turns capped at 60 s"))
c.Open.click();c.Now30.click();tick(113.2);update(1.3)
assert(messages[#messages]:find("Host Timer • This turn's timer was shortened to 30 s",1,true))
ev.unload()
print("PASS English panel, manual wait, cap minimum and formatted public chat")
options.GAMEOPTION_PITBOSS=1
options.GAMEOPTION_SIMULTANEOUS_TURNS=0;ev.loaded();assert(not timer)
options.GAMEOPTION_SIMULTANEOUS_TURNS=1
options.GAMEOPTION_DYNAMIC_TURNS=1;ev.loaded();assert(not timer)
options.GAMEOPTION_DYNAMIC_TURNS=0
options.GAMEOPTION_END_TURN_TIMER_ENABLED=0;ev.loaded();assert(not timer)
options.GAMEOPTION_END_TURN_TIMER_ENABLED=1
fixedSeconds=0;gameTurn=21;length=120;ev.loaded()
assert(timer and update and not c.Open.hidden,"missing Pitboss timer")
local sent=#sends
tick(10);update(.2);c.Open.click();c.Cap90.click()
start(120)
assert(#sends==sent+1 and sends[#sends].left==90)
tick(31);update(.5);c.Open.click();c.Now30.click()
assert(#sends==sent+2 and sends[#sends].left==30)
ev.unload()
print("PASS Pitboss simultaneous turns with computed timer, cap and manual cut")
return "PASS timer controls, chat, auto cap, no increase, stale state, timeout and ownership"
