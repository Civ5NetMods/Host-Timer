param([string]$Loader,[string]$Game,[string]$Package)
$ErrorActionPreference='Stop'
. "$Loader\tests\LuaVM.ps1" -Game $Game
$native=[IO.Path]::GetFullPath("$Package\..\..\Native.dll")
Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Runtime.InteropServices;
public static class ClockTest {
    [DllImport(@"$native",CallingConvention=CallingConvention.Cdecl)]
    static extern int Check(byte[] b,int length,int session);
    public static int Test(string path,int session){
        byte[] raw=File.ReadAllBytes(path);
        int pe=BitConverter.ToInt32(raw,60);
        int section=pe+24+BitConverter.ToUInt16(raw,pe+20);
        int size=BitConverter.ToInt32(raw,pe+80);
        if(size<4096 || size>0x10000000)throw new InvalidDataException();
        byte[] b=new byte[size];
        Buffer.BlockCopy(raw,0,b,0,4096);
        for(int i=0;i<3;i++,section+=40)
            Buffer.BlockCopy(raw,BitConverter.ToInt32(raw,section+20),b,BitConverter.ToInt32(raw,section+12),
                Math.Min(BitConverter.ToInt32(raw,section+16),BitConverter.ToInt32(raw,section+8)));
        return Check(b,size,session);
    }
}
"@
foreach($sample in @(
    @('CivilizationV.exe',0xa06b38),
    @('CivilizationV_DX11.exe',0xa19f40),
    @('CivilizationV_Tablet.exe',0xa1c0b0)
)){
    $err=[ClockTest]::Test("$Game\$($sample[0])",$sample[1])
    if($err){throw "$($sample[0]) Native.c line $err"}
    "PASS $($sample[0])"
}
$result=[PathVM]::Check(@"
local open=assert(package.loadlib([[$native]],'luaopen_Civ5HostTimer'))
local api=open()
assert(select("#",api.Heartbeat(25))==2)
assert(not api.TurnState(1,25) and not api.TurnState(0,26))
local used,shift,before,age,length,bg,pending,left=api.TurnState(0,25)
assert(used==1 and shift==82 and before==97000 and age>=0 and length==142)
assert(bg==0 and pending==1 and left==15)
api.Confirmed(1,25)
assert(select(7,api.TurnState(0,25))==1)
api.Confirmed(0,25)
assert(select(7,api.TurnState(0,25))==0)
api.FinishTurn(0,25)
assert(api.SetCap(0,0,0)==0 and api.TurnState(0,25)==1)
return 'PASS native turn state and confirmation through the Lua interface'
"@)
if($result -notlike 'PASS *'){throw $result}
$result
$result=[PathVM]::Check(@"
local open=assert(package.loadlib([[$Package\Civ5HostTimer.dll]],'luaopen_Civ5HostTimer'))
local api=open()
local sent,reason=api.Shorten(0,8,180,40000,30,0)
assert(api.C5MLCanToggle()==1 and api.Available()==0 and sent==0 and reason=='layout')
return 'PASS DLL rejects a non-game process'
"@)
if($result -notlike 'PASS *'){throw $result}
$result
$ui=[xml][IO.File]::ReadAllText("$Package\C5MLHostTimerInGame.xml")
$layer=$ui.SelectSingleNode('/Context/Container[@ID="TimerHome"]/Container[@ID="TimerLayer" and @Anchor="C,B"]')
if(!$layer -or !$layer.SelectSingleNode('GridButton[@ID="Open"]') -or !$layer.SelectSingleNode('Grid[@ID="Panel"]')){
    throw 'Both timer controls must belong to the movable clock layer'
}
$open=$ui.SelectSingleNode('//GridButton[@ID="Open" and @Anchor="C,B"]')
if(!$open -or $open.Size -ne '80,32' -or !$ui.SelectSingleNode('//Grid[@ID="Panel" and @Anchor="C,B"]')){throw 'Timer layout anchors'}
$seconds=$ui.SelectSingleNode('//EditBox[@ID="Seconds" and @EditMode="1" and @NumberInput="1" and @MaxLength="3"]')
if(!$seconds){throw 'Expected the three-digit seconds field to enter edit mode on focus'}
$ids=@($ui.SelectNodes('//*[@ID]')|ForEach-Object {$_.ID})
if(!$ui.SelectSingleNode('//Grid[@ID="Panel"]/Box[@ID="Opening" and @ConsumeMouse="1" and @Hidden="1"]/Label[@ID="OpeningText"]')){throw 'Missing timer lock overlay'}
if(($ids|Sort-Object -Unique).Count -ne $ids.Count){throw 'Duplicate UI element'}
$source=[IO.File]::ReadAllText("$Package\C5MLHostTimerInGame.lua")
$test=[IO.File]::ReadAllText("$PSScriptRoot\UI.lua")
$result=[PathVM]::Check($test.Replace('-- IDS',("'"+($ids -join "','")+"'")).Replace('-- INSERT MODULE',$source))
if($result -notlike 'PASS *'){throw $result}
$result
