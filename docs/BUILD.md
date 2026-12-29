# Host Timer

## Сборка и проверка

Из папки проекта в Windows PowerShell запустите `./src/Build.ps1`. Нужны соседний Net-Mod-Loader, LLVM для Windows (переменная CIV5_LLVM), установленная игра и 32-битный Windows PowerShell. Локальная тестовая подпись предназначена для совместимой тестовой сборки Net Mod Loader. Автономные тесты не запускают игру.

## Build and test

Place [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader) in a folder named `Net-Mod-Loader` next to `Host-Timer`. Install Civilization V with Brave New World through Steam. Set `CIV5_LLVM` to the directory containing `clang.exe`, `llvm-dlltool.exe` and `ld.lld.exe`. The tests use 32-bit Windows PowerShell.

From the Host Timer repository root, run the following command in Windows PowerShell.

~~~powershell
.\src\Build.ps1
~~~

The script runs the tests without starting the game and writes `out\lab\HostTimer.zip`. The locally signed package requires a matching test build of Net Mod Loader.
