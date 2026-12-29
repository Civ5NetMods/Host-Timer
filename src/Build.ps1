param(
    [string]$Loader="$PSScriptRoot\..\..\Net-Mod-Loader",
    [string]$Game=(Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Steam App 8930').InstallLocation,
    [switch]$Release
)
$ErrorActionPreference='Stop'
$Loader=(Resolve-Path -LiteralPath $Loader).Path
$flavor=if($Release){'official'}else{'lab'}
$out=[IO.Path]::GetFullPath("$PSScriptRoot\..\out\$flavor")
$folder='Host Timer (v 1)'
$package="$out\package\$folder"
[void][IO.Directory]::CreateDirectory($package)
$meta=[xml][IO.File]::ReadAllText("$PSScriptRoot\HostTimer.modinfo")
$contexts=@('C5MLHostTimerInGame.lua','C5MLHostTimerInGame.xml')
$files=$contexts+@('C5ML.module','Civ5HostTimer.dll')
if($meta.Mod.id -cne '325a4ff6-783a-416b-b9f0-d84c91b700b4' -or $meta.Mod.version -ne '1' -or
   $meta.Mod.Properties.Name -cne 'Host Timer' -or $meta.Mod.Properties.Civ5NetMods -ne '1' -or
   $meta.Mod.Properties.ModuleVersion -notmatch '^[1-9]\d*$' -or
   (Compare-Object $files @($meta.Mod.Files.File|ForEach-Object {$_.InnerText}) -CaseSensitive)){throw 'Invalid metadata'}
$all=$files+@('HostTimer.modinfo')
foreach($f in Get-ChildItem -LiteralPath $package -Force){
    if($f.Name -cnotin $all -or $f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Unexpected file'}
}
foreach($file in $contexts){Copy-Item -LiteralPath "$PSScriptRoot\$file" -Destination $package -Force}
$llvm=$env:CIV5_LLVM
if(!$llvm){$llvm=Split-Path (Get-Command llvm-dlltool.exe).Source}
Push-Location -LiteralPath $out
try{
    @('LIBRARY lua51_Win32.dll','EXPORTS','lua_createtable','lua_setfield','lua_pushinteger','lua_pushstring','lua_pushcclosure','lua_tointeger')|Set-Content Lua.def -Encoding ASCII
    @('LIBRARY kernel32.dll','EXPORTS','GetTickCount@0','GetCurrentThreadId@0','GetModuleHandleW@4','VirtualQuery@12')|Set-Content Kernel.def -Encoding ASCII
    @('LIBRARY user32.dll','EXPORTS','GetActiveWindow@0','GetWindowThreadProcessId@8','IsIconic@4')|Set-Content User.def -Encoding ASCII
    foreach($lib in 'Lua','Kernel','User'){
        & "$llvm\llvm-dlltool.exe" -m i386 -k -d "$lib.def" -l "$lib.lib"
        if($LASTEXITCODE){throw "Import $lib"}
    }
    foreach($name in 'Module','Native'){
        $dll=if($name -eq 'Native'){"$out\Native.dll"}else{"$package\Civ5HostTimer.dll"}
        $options=@("-I$Loader\src","-I$PSScriptRoot")
        & "$llvm\clang.exe" --target=i686-pc-windows-msvc -std=c11 -O2 -ffreestanding -Wall -Wextra -Werror @options -c "$PSScriptRoot\$name.c" -o "$name.o"
        if($LASTEXITCODE){throw "Compile $name"}
        & "$llvm\ld.lld.exe" -flavor link /dll /noentry /machine:x86 /nodefaultlib /dynamicbase /nxcompat /Brepro "/implib:$name.lib" "/out:$dll" "$name.o" Lua.lib Kernel.lib User.lib
        if($LASTEXITCODE){throw "Link $name"}
    }
}finally{Pop-Location}
$ps32="$env:WINDIR\SysWOW64\WindowsPowerShell\v1.0\powershell.exe"
& $ps32 -NoProfile -ExecutionPolicy RemoteSigned -File "$PSScriptRoot\..\tests\Run.ps1" -Loader $Loader -Game $Game -Package $package
if($LASTEXITCODE){throw 'Offline tests failed'}
. "$Loader\src\Sign.ps1"
$version=[int]$meta.Mod.Properties.ModuleVersion
Write-ModuleRecord -Path $package -Id HostTimer -Name 'Host Timer' -Version $version -Managed -Release:$Release
foreach($file in $meta.Mod.Files.File){
    $file.SetAttribute('md5',(Get-FileHash -LiteralPath "$package\$($file.InnerText)" -Algorithm MD5).Hash)
}
$utf=[Text.UTF8Encoding]::new($false)
Add-ModuleIcon -Metadata $meta -Path $package -Source "$PSScriptRoot\Icon.dds" -Release:$Release
[IO.File]::WriteAllText("$package\HostTimer.modinfo",$meta.OuterXml,$utf)
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
Add-Type -Path "$Loader\installer\ModulePackage.cs","$Loader\installer\WorkshopUpdate.cs","$Loader\installer\VersionCatalog.cs" -ReferencedAssemblies System.dll,System.Core.dll,System.Xml.dll,System.IO.Compression.dll,System.Web.Extensions.dll
$zip="$out\HostTimer.zip"
$stream=[IO.File]::Create($zip)
try{
    $archive=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create)
    try{
        foreach($file in $all){
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,"$package\$file","$folder/$file")
        }
    }finally{$archive.Dispose()}
}finally{$stream.Dispose()}
if($Release){$pin=(Get-ReleaseChannel).modulePublicKey}
else{
    $key=Open-LabSigner
    try{$pin=[Convert]::ToBase64String($key.Key.Export([Security.Cryptography.CngKeyBlobFormat]::EccPublicBlob))}
    finally{$key.Dispose()}
}
if([ModulePackage]::ValidateArchive('HostTimer',[IO.File]::ReadAllBytes($zip),$pin) -ne $version){throw 'Invalid signed archive'}

if([ModulePackage]::Repository('Civ5NetMods/Net-Mod-Loader','HostTimer') -cne 'Civ5NetMods/Host-Timer'){throw 'Repository mismatch'}
$hash=(Get-FileHash -LiteralPath $zip).Hash
[IO.File]::WriteAllText("$zip.sha256","$hash  HostTimer.zip"+[char]10,$utf)
"PASS $flavor Host Timer $hash"
