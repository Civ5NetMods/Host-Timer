local link=PopupPriority["__Civ5ModLoader_12b7b28e_4384_4337_bdca_855387c8b75e_attach"]
if not link or link.kind~="InGame" then return end
local entry=link.entry
local api=entry.module
local C=Controls
local token={}
local lang=Locale.GetCurrentLanguage()
local ru=lang=="ru_RU" or type(lang)=="table" and lang.Type=="ru_RU"
local function tr(a,b) if ru then return a else return b end end
local unit=tr(" с"," s")
local manual={15,30,60,90}
local caps={60,90,120,150}
local prefix="Host Timer • "
local minCap,waitSeconds,firstTurn=30,15,21
local fixed,opening,manualUsed,advance,currentCap
local active,opened,turn,panelTurn,cap,autoDone,received,request,locked
local lateSince,attempted,background,awaitShift,previewUntil
local now,refresh=0,0
local nextLayout,buttonX,buttonY,panelY=0
local mpPath="/InGame/WorldView/MPTurnPanel/"
local attached
-- Share the native clock's visibility, stacking order and input layer.
-- Only move our own container, never the timer or the update context.
local function timerBounds()
    local clock=ContextPtr:LookUpControl(mpPath.."TurnTimeRoot")
    if not clock then return end
    if attached==nil then
        attached=pcall(C.TimerLayer.ChangeParent,C.TimerLayer,clock)
        if not attached then print("HostTimer could not attach controls to clock") end
    end
    local queue=ContextPtr:LookUpControl(mpPath.."TurnQueueGrid")
    if not queue then return end
    local hidden=queue:IsHidden()
    local height=hidden and 0 or queue:GetSizeY()
    if not hidden and height<=0 then return end
    return height,clock:GetSizeX(),clock:GetSizeY()
end
-- Mirror MPTurnPanel's wrap width if its controls are not exposed to this context.
local wrapWidth,queueHeight
local function estimateQueue()
    local width=UIManager:GetScreenSizeVal()
    if wrapWidth==width then return queueHeight end
    local icon=width>1024 and 64 or 32
    local columns=math.max(1,math.floor((width-(width>1440 and 1050 or 800))/icon))
    local count=0
    for i=0,GameDefines.MAX_MAJOR_CIVS-1 do
        if Players[i] and Players[i]:IsAlive() then count=count+1 end
    end
    local barbs=Players[GameDefines.BARBARIAN_PLAYER]
    if barbs and barbs:IsAlive() then count=count+1 end
    wrapWidth,queueHeight=width,icon*math.max(1,math.ceil(count/columns))
    return queueHeight
end
local function placeButton()
    nextLayout=now+1
    local ok,queue,w,h=pcall(timerBounds)
    if not ok or not queue then
        local known,estimate=pcall(estimateQueue)
        queue,w,h=known and estimate or 64,100,40
    end
    -- Centre on the clock label, clear the 100 px dial and the rows beneath it.
    local x=math.ceil((math.max(100,w)+C.Open:GetSizeX())/2)+8
    local bottom=queue+(queue>0 and 5 or 0)
    local y=math.max(0,math.floor((h-C.Open:GetSizeY())/2))
    if not attached then y=y+bottom end
    local panel=math.max(110-(attached and bottom or 0),y+C.Open:GetSizeY()+6)
    if x==buttonX and y==buttonY and panel==panelY then return end
    C.Open:SetOffsetVal(x,y)
    C.Panel:SetOffsetVal(0,panel)
    buttonX,buttonY,panelY=x,y,panel
end
local function log(text)
    print("HostTimer turn="..tostring(turn).." "..text)
end
local function tell(text)
    Events.GameplayAlertMessage(prefix..text)
end
local function announce(text)
    local ok,result=pcall(Network.SendChat,"[COLOR:141:210:161:255]"..prefix..text.."[ENDCOLOR]")
    if not ok or result==false then log("chat unavailable") end
end
local function option(name)
    local v=PreGame.GetGameOption("GAMEOPTION_"..name)
    return v==true or v==1
end
local function host()
    return active and entry.timerOwner==token and entry.enabled and entry.state=="ready"
        and entry.module==api and Game.IsNetworkMultiPlayer() and Matchmaking.IsHost()
end
local function stopBackground()
    if background and entry.timerOwner==token then api.SetCap(0,0,0) end
    background=nil
end
local function armBackground()
    local pending=not autoDone and currentCap
    if (cap or pending) and api.SetCap and api.Heartbeat then
        local id=Game.GetActivePlayer()
        if Players[id] and Players[id]:IsSimultaneousTurns() then
            background=api.SetCap(id,turn,cap or 0,pending or 0)==1
            if not background then log("background unavailable, UI only") end
            return
        end
    end
    stopBackground()
end
local function finishCap()
    autoDone=true
    if background and api.FinishTurn then api.FinishTurn(Game.GetActivePlayer(),turn) end
end
local function close()
    opened=false
    C.Panel:SetHide(true)
end
local function caption()
    C.OpenText:SetText(cap and (cap..unit) or tr("Таймер","Timer"))
    C.Setting:SetText(cap and (tr("Лимит со следующего хода — ","Next turn limit — ")..cap..unit)
        or tr("Сейчас действует таймер игры","Using the game timer"))
end
local function readState()
    if api.TurnState then return api.TurnState(Game.GetActivePlayer(),turn) end
end
local function restoreTurn()
    local used,shift,before,age,length,bg,pending,left=readState()
    if not used then return end
    manualUsed,advance,autoDone=used==1,shift,true
    if not manualUsed and shift>0 then currentCap=length-shift end
    if pending==1 then
        request={before=before/1000,at=now,length=length,auto=not manualUsed,left=left}
    elseif bg==1 then
        awaitShift={before=before/1000,at=now-age/1000,length=length}
    end
end
local function disable()
    log("no local confirmation, disabled")
    request,locked,cap,currentCap=nil,true,nil,nil
    stopBackground()
    close();caption();C.Open:SetHide(true)
    tell(tr("Таймер не подтвердил изменение. Мод остановлен.","No timer confirmation. Changes disabled."))
end
-- Compare the jump with the requested shift plus ordinary time since send.
-- The native timestamp also covers a stalled UI and a minimized window.
local function moved(r)
    if not received or received==r.sample or received.length~=r.length then return false end
    local _,_,before,age=readState()
    if api.Confirmed and not age then return false end
    local dt=age and age/1000 or now-r.at
    local start=before and before/1000 or r.before
    local shift=r.auto==false and r.length-r.left-start or advance
    local delta=received.elapsed-start
    return delta>dt+0.12 and delta>=shift-0.75 and delta<=shift+dt+0.75
end
local function confirmRequest()
    local r=request
    if not r or not moved(r) then return end
    request=nil
    if api.Confirmed then api.Confirmed(Game.GetActivePlayer(),turn) end
    if r.auto then
        if background then log("local clock confirmed source=ui") end
    else
        announce(string.format(tr("Таймер текущего хода сокращён до %d с",
            "This turn's timer was shortened to %d s"),r.left))
    end
end
local function changeTurn()
    local t=Game.GetGameTurn()
    if turn==t then return end
    -- A timer sync carries no turn number. Never confirm it with the
    -- next turn's samples or issue another command over an unresolved one.
    confirmRequest()
    if request then disable() end
    close()
    turn=t
    currentCap=cap
    received,request,autoDone,lateSince,attempted=nil,nil,false,nil,false
    awaitShift,previewUntil=nil,nil
    manualUsed,advance=false,0
    if not locked then restoreTurn() end
    opening=nil
    local elapsed=Game.GetElapsedGameTurns()
    if not fixed and elapsed<firstTurn then
        local unlock=turn-elapsed+firstTurn
        opening=string.format(tr("Управление таймером доступно с %d-го хода.",
            "Timer controls unlock on turn %d."),unlock)
        if fixed==nil then
            opening=string.format(tr("Не удалось определить тип таймера. Настройки откроются с %d-го хода.",
                "Could not read the timer type. Controls unlock on turn %d."),unlock)
        end
    end
    C.OpeningText:SetText(opening or "")
    C.Opening:SetHide(not opening)
    for _,v in ipairs(caps) do C["Cap"..v]:SetDisabled(opening~=nil) end
    C.Apply:SetDisabled(opening~=nil)
    C.Clear:SetDisabled(opening~=nil)
    C.Seconds:SetHide(opening~=nil)
end
-- Cover unadjusted samples until the host actually sees the new clock.
-- Leave the actual timer sample untouched for validation and confirmation.
local function showStart(length,elapsed)
    local label=ContextPtr:LookUpControl(mpPath.."TimerCountDown")
    if not label then return end
    local left=math.ceil(currentCap-elapsed)
    label:SetText(left<60 and (left.."s") or string.format("%dm %ds",math.floor(left/60),left%60))
    local fraction=1-(currentCap-elapsed)/length
    local meter=ContextPtr:LookUpControl(mpPath.."EndTurnTimeMeter")
    if meter then meter:SetPercents(fraction,fraction) end
end
local function sample(progress)
    if not active or type(progress)~="number" then return end
    if turn~=Game.GetGameTurn() then changeTurn() end
    local length=getEndTurnTimerLength()
    if currentCap and not opening and not locked and (not autoDone or (request and request.auto) or awaitShift) and
        length and length>currentCap and length<=86400 and progress>=0 and length*progress<math.min(3,length-currentCap) and
       turn>0 and Game.GetElapsedGameTurns()>0 and host() then
        previewUntil=previewUntil or now+3
        if now<previewUntil then pcall(showStart,length,length*progress) end
    end
    if not (length and length>0 and length<=86400 and progress>0 and progress<1) then
        received=nil
        return
    end
    received={length=length,elapsed=length*progress,at=now}
    -- Send from the next UI update, outside the engine's timer callback.
    if currentCap and not autoDone and not attempted and received.elapsed<=3 then refresh=now end
end
local function usable()
    return host() and not opening and not locked and not request and received and turn==Game.GetGameTurn()
        and now-received.at<0.6 and Game.GetElapsedGameTurns()>0
end
local function remaining()
    return received.length-received.elapsed
end
local function manualReason(seconds)
    if opening then return "opening" end
    if Game.GetElapsedGameTurns()==0 then return "zero" end
    if manualUsed then return "used" end
    if request or awaitShift or (currentCap and not autoDone and received and received.length>currentCap) or
        (received and received.elapsed<advance) then return "pending" end
    if not usable() or panelTurn~=turn then return "stale" end
    -- The game adds the removed time to its clock when applying the cap.
    if remaining()<seconds+1 then return "short" end
    if seconds==15 and received.elapsed-advance<waitSeconds then return "early" end
end
local function updateButtons()
    local ok=usable()
    for _,v in ipairs(manual) do
        local button=C["Now"..v]
        -- Allow clicks on dimmed choices so the host can read the specific reason.
        button:SetDisabled(opening~=nil)
        button:SetAlpha(manualReason(v) and 0.5 or 1)
    end
    C.Now:SetText(tr("Оставить на этом ходу","Leave this turn")..
        (ok and ("  ·  "..math.ceil(remaining())..unit) or ""))
end
local function rejection(reason,auto,seconds)
    if auto then log("limit skipped: "..tostring(reason)) end
    local detail
    if reason=="opening" then
        detail=opening
    elseif reason=="zero" then
        detail=tr("На нулевом ходу таймер не работает. Можно задать лимит на следующие ходы.",
            "The timer has not started yet. You can set a limit for future turns.")
    elseif reason=="used" then
        detail=tr("Этот ход уже сокращён вручную. Повторить можно только на следующем ходу.",
            "You already shortened this turn manually. You can do it once per turn.")
    elseif reason=="early" then
        local wait=math.ceil(waitSeconds-(received.elapsed-advance))
        detail=string.format(tr("Оставить 15 с можно через %d с. С начала хода должно пройти 15 с.",
            "Wait %d s. You can leave 15 seconds after the first 15 seconds of the turn."),wait)
    elseif reason=="pending" then
        detail=tr("Игра ещё применяет предыдущее изменение таймера.","The game is still applying the previous timer change.")
    elseif reason=="paused" then
        detail=tr("Игра на паузе.","The game is paused.")
    elseif reason=="cooldown" or reason=="busy" then
        detail=tr("Подожди пару секунд и попробуй снова.","Wait a couple of seconds and try again.")
    elseif reason=="missing" or reason=="slicing" then
        detail=tr("Игра ждёт подключения игроков.","Waiting for players to connect.")
    elseif reason=="short" then
        detail=string.format(tr("Чтобы оставить %d с, на таймере должно быть хотя бы %d с.",
            "To leave %d s, the timer must have at least %d s remaining."),seconds,seconds+1)
    elseif reason=="ended" then
        detail=tr("Ход уже завершён.","The turn has already ended.")
    elseif reason=="late" then
        detail=tr("Начало хода уже прошло.","The turn is already underway.")
    elseif reason=="ai" or reason=="stale" or reason=="turn" then
        detail=tr("Дождись начала отсчёта на этом ходу.","Wait for this turn's countdown to start.")
    elseif reason=="timing" then
        detail=tr("Показания таймера обновляются. Дождись следующей секунды.","The clock is updating. Wait for the next second.")
    elseif reason=="mode" then
        detail=tr("Для сокращения времени нужны одновременные ходы.","Shortening the timer requires simultaneous turns.")
    else
        if not auto then log("timer command failed: "..tostring(reason)) end
        detail=tr("Игра не приняла команду. Время хода осталось прежним.","The timer command failed. The turn length is unchanged.")
    end
    tell((auto and tr("Лимит на этом ходу не применён. ","Turn limit skipped. ") or "")..detail)
end
local function issue(seconds,auto)
    if not auto then
        if not request and not manualUsed and advance==0 then restoreTurn() end
        local reason=manualReason(seconds)
        if reason then return false,reason end
    end
    if not usable() then return false,"stale" end
    local length,elapsed=received.length,received.elapsed
    local id=Game.GetActivePlayer()
    if not Players[id] or not Players[id]:IsSimultaneousTurns() then return false,"mode" end
    local previous=received
    local result,reason=api.Shorten(id,turn,length,math.floor(elapsed*1000+0.5),seconds,auto and 1 or 0)
    if result~=1 then return false,reason or "unknown" end
    if auto then advance=length-seconds else manualUsed=true end
    request={sample=previous,at=now,left=seconds,auto=auto,length=length,before=elapsed}
    autoDone=true
    return true
end
local function update(dt)
    now=now+dt
    if now<refresh then return end
    refresh=now+0.1
    if not host() then stopBackground();close();C.Open:SetHide(true);return end
    if not locked and now>=nextLayout then placeButton() end
    changeTurn()
    -- A background send prevents a duplicate. Only a new clock reading
    -- confirms that the local copy of the broadcast has taken effect.
    local minimized=false
    if background then
        local shift,iconic,t,source,gap,cost,result=api.Heartbeat(turn)
        minimized=iconic==1
        if t then
            log(string.format("auto turn=%d source=%s gapMs=%d costMs=%d result=%s",
                t,source,gap,cost,result))
        end
        if shift>0 and advance==0 and not manualUsed then
            restoreTurn()
        end
    end
    if awaitShift then
        local r=awaitShift
        if moved(r) then
            awaitShift=nil
            log("local clock confirmed source=minimized")
        elseif now-r.at>=4 then
            log("background clock unconfirmed")
            awaitShift=nil
        end
    end
    confirmRequest()
    if request and now-request.at>=4 then
        disable()
        return
    end
    if currentCap and not autoDone and not minimized and usable() then
        local elapsed=received.elapsed
        if elapsed>3 then
            -- A trailing update from the old clock must not consume the new turn.
            -- Never send until we actually see a new, running clock in its window.
            lateSince=lateSince or now
            if now-lateSince>=3 then
                finishCap()
                rejection("late",true,currentCap)
            end
        elseif received.length<=currentCap then
            finishCap()
        else
            attempted=true
            local sent,reason=issue(currentCap,true)
            if not sent and reason~="minimized" and elapsed>=2.5 then
                finishCap()
                rejection(reason,true,currentCap)
            end
        end
    end
    if opened then updateButtons() end
end
local function restoreSeconds()
    C.Seconds:SetText(tostring(cap or 90))
end
local function choose(value)
    if not host() or not opened or panelTurn~=Game.GetGameTurn() or locked then return end
    if opening then tell(opening);return end
    if value and (value<minCap or value>999 or value~=math.floor(value)) then
        restoreSeconds()
        tell(tr("Лимит на следующие ходы — от 30 до 999 секунд. Оставить 15 секунд можно только на текущем ходу.",
            "Enter 30 to 999 seconds for future turns. You can only leave 15 seconds on the current turn."));return
    end
    if value~=cap then
        cap=value
        armBackground()
        caption()
        announce(cap and (tr("Со следующего хода лимит ","Next turns capped at ")..cap..unit)
            or tr("Со следующего хода действует обычный таймер.","Normal timer from the next turn."))
    end
    close()
end
local function bind(id,text,fn)
    C[id.."Text"]:SetText(text)
    C[id]:RegisterCallback(Mouse.eLClick,fn)
end
local function initUI()
    C.Title:SetText("Host Timer")
    C.Future:SetText(tr("Лимит на следующие ходы","Limit for subsequent turns"))
    C.Hint:SetText(tr("Короткие ходы останутся без изменений. Лимит действует до выхода из партии.",
        "Shorter turns are unchanged. The limit lasts until you leave the game."))
    C.Units:SetText(tr("сек.","sec."))
    bind("Open",tr("Таймер","Timer"),function()
        if opened then close();return end
        if not host() or locked then return end
        changeTurn()
        if locked then return end
        panelTurn=turn
        opened=true
        restoreSeconds()
        updateButtons()
        C.Panel:SetHide(false)
        if opening then tell(opening) end
    end)
    C.Open:SetToolTipString(tr("Изменить время хода","Change turn time"))
    bind("Close","X",close)
    for _,v in ipairs(manual) do
        bind("Now"..v,v..unit,function()
            if not opened or not host() or panelTurn~=Game.GetGameTurn() then return end
            local sent,reason=issue(v,false)
            if sent then close() else rejection(reason,false,v) end
        end)
    end
    for _,v in ipairs(caps) do bind("Cap"..v,v..unit,function() choose(v) end) end
    bind("Apply",tr("Применить","Apply"),function()
        local text=C.Seconds:GetText() or ""
        choose(text:match("^%d%d%d?$") and tonumber(text) or 0)
    end)
    bind("Clear",tr("Сбросить лимиты","Reset limits"),function() choose(nil) end)
    caption()
end
local function stop()
    stopBackground()
    if active then
        active=false
        Events.EndTurnTimerUpdate.Remove(sample)
        ContextPtr:ClearUpdate()
    end
    if entry.timerOwner==token then entry.timerOwner=nil end
    close();C.Open:SetHide(true)
    if attached then C.TimerLayer:ChangeParent(C.TimerHome) end
    attached=nil
    cap,currentCap,locked,request,received,turn,awaitShift=nil,nil,nil,nil,nil,nil,nil
end
local function start()
    stop()
    if not Game.IsNetworkMultiPlayer() or not Matchmaking.IsHost() then return end
    if not option("END_TURN_TIMER_ENABLED") or not option("SIMULTANEOUS_TURNS")
        or option("DYNAMIC_TURNS") or option("PITBOSS") then return end
    if not api or not api.Available or api.Available()~=1 or not getEndTurnTimerLength then
        log("timer interface unavailable");return
    end
    wrapWidth,queueHeight=nil,nil
    -- Zero means a game-calculated duration. DYNAMIC_TURNS concerns turn order.
    local known,seconds=pcall(PreGame.GetPitbossTurnTime)
    fixed=nil
    if known and tonumber(seconds) then fixed=tonumber(seconds)>0 end
    initUI()
    placeButton()
    entry.timerOwner=token
    active=true
    changeTurn()
    Events.EndTurnTimerUpdate.Add(sample)
    ContextPtr:SetUpdate(update)
    C.Open:SetHide(false)
end
link.events={loaded=start,hostChanged=start,unload=stop}
