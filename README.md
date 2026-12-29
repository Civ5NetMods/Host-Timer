# Host Timer

[Русский](#ru) · [English](#en)

<a id="ru"></a>
## Русский

**Мод нужен только хосту.** Host Timer позволяет сократить время текущего хода и задать лимит для следующих ходов. Остальные участники могут играть без модов.

### Как пользоваться таймером

В настройках партии выберите одновременные ходы и включите таймер. В игре нажмите **«Таймер»** внизу экрана рядом с часами.

Если игра сама рассчитывает время хода, управление таймером доступно с 21-го хода. При фиксированном времени лимит на следующие ходы можно задать уже на нулевом ходу.

- **Текущий ход.** В верхнем ряду выберите, сколько времени оставить всем игрокам. Оставить 30, 60 или 90 секунд можно сразу после начала отсчёта. Кнопка «15 с» доступна, когда с начала хода прошло 15 секунд. Вручную сократить время можно один раз за ход. Добавить время нельзя.
- **Следующие ходы.** В нижнем ряду выберите лимит или введите от 30 до 999 секунд и нажмите **«Применить»**. Лимит начнёт действовать со следующего хода. Например, при лимите 60 секунд ход на 90 секунд сократится до минуты, а ход на 45 секунд останется без изменений.
- **Сброс лимита.** Нажмите на кнопку с числом секунд рядом с часами и выберите **«Сбросить лимиты»**. Со следующего хода игра вернётся к обычному таймеру. При выходе из партии лимит тоже сбрасывается.

Если кнопка в верхнем ряду потускнела, нажмите на неё, чтобы узнать причину. После сокращения хода полоска таймера может резко сдвинуться. Ориентируйтесь на обратный отсчёт.

Когда вы вручную сокращаете ход, задаёте или сбрасываете лимит, все игроки видят сообщение в общем чате. При автоматическом применении лимита сообщение не повторяется.

### Установка

Нужны Windows, Steam-версия Civilization V с Brave New World и [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader).

Если Net Mod Loader уже установлен, запустите Civilization V. В главном меню игры выберите «Сетевые модификации». Обновите список, нажмите «Установить» рядом с Host Timer и выберите «Активировать моды».

Если у вас ещё нет Net Mod Loader, установите его по [инструкции](https://github.com/Civ5NetMods/Net-Mod-Loader/blob/main/docs/GUIDE.ru.md), затем установите Host Timer через меню игры.

#### Установка вручную

Если мода нет в списке, установите его из архива. Для этого тоже нужен Net Mod Loader.

1. Закройте игру и скачайте [HostTimer.zip](https://github.com/Civ5NetMods/Host-Timer/releases/latest/download/HostTimer.zip).
2. Распакуйте архив в `Документы\My Games\Sid Meier's Civilization 5\MODS`. Внутри должна появиться папка `Host Timer (v 1)`.
3. Снова запустите Civilization V и убедитесь, что Host Timer включён в разделе **«Сетевые модификации»**.

[Сборка и проверка](docs/BUILD.md) · [Лицензия](LICENSE)

---

<a id="en"></a>
## English

**Only the host needs the mod.** Host Timer lets you shorten the current turn and set a time limit for future turns. Other players can play without mods.

### How to use the timer

In the game setup, select simultaneous turns and enable the turn timer. During the game, click **Timer** next to the clock at the bottom of the screen.

If the game calculates the turn length automatically, the controls unlock on turn 21. With a fixed timer, you can set a limit for future turns as early as turn 0.

- **Current turn.** Use the top row to choose how much time everyone has left. You can leave 30, 60 or 90 seconds as soon as the countdown starts. The **15 s** button becomes available after 15 seconds. You can manually shorten each turn only once. You can’t add time.
- **Future turns.** Choose a limit in the bottom row or enter a value from 30 to 999 seconds and click **Apply**. The limit takes effect next turn. For example, a 60-second limit cuts a 90-second turn to one minute and leaves a 45-second turn unchanged.
- **Resetting the limit.** Click the button showing the limit next to the clock, then select **Reset limits** to return to the normal timer from the next turn. Leaving the game also resets the limit.

If a button in the top row is dimmed, click it to see why. The timer bar may jump forward when a turn is shortened. Check the countdown to see how much time is left.

Everyone sees a message in chat when you manually shorten a turn, set a limit or reset it. The mod applies the limit at the start of each turn without repeating the message.

### Installation

You’ll need Windows, the Steam version of Civilization V with Brave New World and [Net Mod Loader](https://github.com/Civ5NetMods/Net-Mod-Loader).

If you already have Net Mod Loader installed, start Civilization V. Select **Multiplayer Mods** from the main menu. Refresh the list, click **Install** next to Host Timer, then click **Activate mods**.

If you don’t have Net Mod Loader yet, follow the [installation guide](https://github.com/Civ5NetMods/Net-Mod-Loader/blob/main/docs/GUIDE.en.md), then install Host Timer from the main menu.

#### Manual installation

If the mod isn’t listed, install it from the ZIP file. You’ll still need Net Mod Loader.

1. Close the game and download [HostTimer.zip](https://github.com/Civ5NetMods/Host-Timer/releases/latest/download/HostTimer.zip).
2. Extract the archive into `Documents\My Games\Sid Meier's Civilization 5\MODS`. You should see a folder named `Host Timer (v 1)` inside.
3. Restart Civilization V and make sure Host Timer is enabled under **Multiplayer Mods**.

[Build and test](docs/BUILD.md) · [License](LICENSE)
