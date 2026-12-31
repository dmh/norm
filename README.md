<p align="center">
  <img src="docs/icon.png" width="110" alt="Norm icon: a black spirit level with a green glass tube, and the bubble is not in the middle">
</p>

<h1 align="center">Norm</h1>

<p align="center">
  <b>The system monitor for Mac that you don't have to watch.</b><br>
  Norm learns what is normal on your Mac, and shows you when something is not. It is free and open source.
</p>

- **Shows what is not normal.**
  - Most of the time your Mac is fine, and you don't need numbers for that.
  - Norm asks for your attention only when the CPU, the GPU or the memory is not normal: then its icon turns orange or red.

- **Learns what is normal for you.**
  - Some Macs are busy all day, others almost never.
  - Norm learns how busy yours usually is, and tells you when it is clearly busier than that.

- **Small and simple.**
  - Three small icons, and one short menu for each: what is going on, and which apps use the most.
  - There is nothing to set up, and there are no extra features.

- **Easy on the battery.**
  - Norm itself uses less than 1% of the CPU.
  - On battery it measures less often, and while the screen is off it stops.

- **Private.**
  - What Norm measures stays on your Mac.
  - There is no account, no tracking and no ads.

<p align="center">
  <b>Normal.</b> You don't have to look.
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/normal-dark.png">
    <img src="docs/normal-light.png" width="400" alt="The three icons of Norm in the menu bar, in their normal colors">
  </picture>
</p>

<p align="center">
  <b>Not normal.</b> Click the orange icon to see which app it is.
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/cpu-dark.png">
    <img src="docs/cpu-light.png" width="400" alt="The icon of the CPU is orange, and its menu is open: the CPU is busier than usual, and Photos uses the most">
  </picture>
</p>

## Privacy and security

### What Norm keeps

<!-- The table names the longest time. After a stop (the screen was off, or another user worked), the graphs and lists
     start again, but a closed menu keeps what it last showed until it opens again. -->

| What | Where | Until |
|---|---|---|
| **Your usual level:** how busy the CPU and the GPU were in each minute, for the last 168 hours of use | In a settings file on your Mac | You [delete it](#remove-norm) |
| **The graphs** of the last 5 minutes, and **the lists of apps** of the last 30 seconds | In memory (RAM) | You quit Norm |

### What Norm never does

- **Send what it measures.** The numbers and the names of your apps stay on your Mac.
- **Go online by itself.** It does so only when you check for updates. GitHub then sees your IP address and your
  versions of Norm and macOS.
- **Ask for a permission to measure.** It needs none.
- **Quit your apps.** It only shows which ones use the most, and you decide what to do.
- **Install an update without the author's signature,** even if somebody steals this GitHub account.

## Install

You need a Mac with Apple silicon and macOS 14 or later. Norm is tested on macOS 27.

Paste this line in Terminal and press Return. It installs and starts Norm, and turns on "Start at Login":

```sh
curl -fsSL https://raw.githubusercontent.com/dmh/norm/main/install.sh | sh
```

Now you have three new icons in the menu bar. To move one, hold <kbd>Command</kbd> and drag it.

## The three icons

They are always in the menu bar. You don't have to read them: their colors tell you if all is normal.

<table>
  <tr>
    <th></th>
    <th width="170">Normal</th>
    <th width="170">Busier than usual</th>
    <th width="170">Much busier than usual</th>
  </tr>
  <tr>
    <td><b>CPU</b><br>It does most of the work. Each column is one core of the CPU. A fuller column is a busier core.</td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/cpu-normal-dark.png"><img src="docs/icons/cpu-normal-light.png" width="144" alt="CPU icon in teal and blue"></picture></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/cpu-busy-dark.png"><img src="docs/icons/cpu-busy-light.png" width="144" alt="CPU icon in orange"></picture></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/cpu-very-busy-dark.png"><img src="docs/icons/cpu-very-busy-light.png" width="144" alt="CPU icon in red"></picture></td>
  </tr>
  <tr>
    <td><b>GPU</b><br>It draws videos, games and 3D. The icon is a graph of the last 30 seconds.</td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/gpu-normal-dark.png"><img src="docs/icons/gpu-normal-light.png" width="144" alt="GPU icon in purple"></picture></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/gpu-busy-dark.png"><img src="docs/icons/gpu-busy-light.png" width="144" alt="GPU icon in orange"></picture></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/gpu-very-busy-dark.png"><img src="docs/icons/gpu-very-busy-light.png" width="144" alt="GPU icon in red"></picture></td>
  </tr>
  <tr>
    <td><b>Memory</b><br>The number is the free memory in GB.</td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/memory-normal-dark.png"><img src="docs/icons/memory-normal-light.png" width="144" alt="6.3 in black or white"></picture></td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/memory-tight-dark.png"><img src="docs/icons/memory-tight-light.png" width="144" alt="0.8 in orange"></picture><br>Tight: macOS works hard to make room</td>
    <td align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/memory-full-dark.png"><img src="docs/icons/memory-full-light.png" width="144" alt="0.3 in red"></picture><br>Full: your Mac can get slow</td>
  </tr>
</table>

- **Teal and blue columns:** teal is for the efficiency cores, which do light work and save power. Blue is for the
  performance cores, which do heavy work.
- **One full column is normal.** Its top is orange and red, but the rest of the icon isn't. When the whole CPU is busier
  than usual, the whole icon changes its color.
- **The dashed line** in the GPU icon is [your usual level](#your-usual-level).

## The menus

Click an icon to open its menu. While it is open, it is up to date every second.

<table>
  <tr>
    <th>CPU</th>
    <th>GPU</th>
    <th>Memory</th>
  </tr>
  <tr>
    <td valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/menus/cpu-dark.png"><img src="docs/menus/cpu-light.png" width="248" alt="The menu of the CPU: normal, 8%"></picture></td>
    <td valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/menus/gpu-dark.png"><img src="docs/menus/gpu-light.png" width="248" alt="The menu of the GPU: normal, 5%"></picture></td>
    <td valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/menus/memory-dark.png"><img src="docs/menus/memory-light.png" width="248" alt="The menu of the memory: normal, 11.8 GB free"></picture></td>
  </tr>
</table>

- **The first lines** say if all is normal, and what helps if it isn't. The number is how busy the whole CPU or GPU is,
  or how much memory is free.
- **The graph** shows the last 5 minutes. The dashed line is your usual level.
- **The apps** are the five that use the most. In the menus of the CPU and the GPU, they add up to the number at the top,
  together with "All others".
- **The small gray line** under an app shows the largest programs that run in it. "Short tasks" are programs that have
  already ended.
- **macOS** is everything that belongs to macOS and isn't an app, like "drawing windows" or "Spotlight". The menu of the
  memory shows it only when one of its parts uses 1 GB or more.
- **The colored bar** is all the memory of your Mac. The list below it explains the colors.
- **The check mark** means that Norm starts when you log in. Click "Start at Login" to turn it on or off.

## All states of the menus

The icon and the first lines of its menu tell you what is going on. Here is everything that they can say. Below the
first lines, each menu goes on as in the pictures above.

### CPU

<table>
  <tr>
    <th width="326">You see</th>
    <th>It means</th>
    <th>What you can do</th>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-normal-dark.png"><img src="docs/states/cpu-normal-light.png" width="300" alt="Normal, 8%"></picture></td>
    <td>The CPU is below your usual level.</td>
    <td>Nothing.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-little-dark.png"><img src="docs/states/cpu-little-light.png" width="300" alt="A little busier than usual, 31%"></picture></td>
    <td>The CPU is above your usual level, but not enough for a color.</td>
    <td>Nothing.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-busy-dark.png"><img src="docs/states/cpu-busy-light.png" width="300" alt="Busier than usual, 47%, in orange"></picture></td>
    <td>The CPU has clearly more work than usual.</td>
    <td>Look at the first app in the menu: it uses the most. If you know why, all is fine.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-very-busy-dark.png"><img src="docs/states/cpu-very-busy-light.png" width="300" alt="Much busier than usual, 94%, in red"></picture></td>
    <td>The CPU has almost no room left, so your Mac can feel slow.</td>
    <td>Wait until the first app in the menu is done, or quit it.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-stuck-app-dark.png"><img src="docs/states/cpu-stuck-app-light.png" width="300" alt="Mail keeps a full core busy, 15%"></picture></td>
    <td>One app has filled a core for 2 minutes or more. The icon keeps its colors, because the other cores are free.</td>
    <td>If the app does long work for you, wait. If not, quit it and open it again.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-stuck-program-dark.png"><img src="docs/states/cpu-stuck-program-light.png" width="300" alt="node keeps a full core busy, 15%"></picture></td>
    <td>The same, but it is a program that runs in an app. Here it is "node" in Terminal.</td>
    <td>If you didn't start long work with it, stop it.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-stuck-macos-dark.png"><img src="docs/states/cpu-stuck-macos-light.png" width="300" alt="macOS keeps a full core busy, 15%"></picture></td>
    <td>The same, but it is a part of macOS. Here it looks at your photos.</td>
    <td>Wait. If it doesn't end, restart your Mac.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-hot-dark.png"><img src="docs/states/cpu-hot-light.png" width="300" alt="Your Mac is hot, 94%"></picture></td>
    <td>macOS slows the CPU down to cool it. This message comes before all others. Its dot is orange or red, but the icon only shows how busy the CPU is.</td>
    <td>Quit the apps that use the most, if you don't need them now.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-measuring-dark.png"><img src="docs/states/cpu-measuring-light.png" width="300" alt="Measuring, 29%"></picture></td>
    <td>Norm has just started, or the screen was off. There is no color yet.</td>
    <td>Wait 30 seconds.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-first-hour-dark.png"><img src="docs/states/cpu-first-hour-light.png" width="300" alt="Not busy, 8%"></picture></td>
    <td>In the first hour, Norm doesn't know your usual level yet. The dashed line is a guess: 20%.</td>
    <td>Use your Mac as always.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-first-hour-busy-dark.png"><img src="docs/states/cpu-first-hour-busy-light.png" width="300" alt="Busy, 47%, in orange"></picture></td>
    <td>The first hour, and the CPU is clearly above the guess.</td>
    <td>Look at the first app in the menu.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/cpu-first-hour-very-busy-dark.png"><img src="docs/states/cpu-first-hour-very-busy-light.png" width="300" alt="Very busy, 94%, in red"></picture></td>
    <td>The first hour, and the CPU has almost no room left.</td>
    <td>Wait until the first app in the menu is done, or quit it.</td>
  </tr>
</table>

### GPU

<table>
  <tr>
    <th width="326">You see</th>
    <th>It means</th>
    <th>What you can do</th>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-normal-dark.png"><img src="docs/states/gpu-normal-light.png" width="300" alt="Normal, 5%"></picture></td>
    <td>The GPU is below your usual level.</td>
    <td>Nothing.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-idle-dark.png"><img src="docs/states/gpu-idle-light.png" width="300" alt="Normal, 0%. No app uses the GPU now"></picture></td>
    <td>The GPU has nothing to do, so there is no list of apps.</td>
    <td>Nothing.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-little-dark.png"><img src="docs/states/gpu-little-light.png" width="300" alt="A little busier than usual, 31%"></picture></td>
    <td>The GPU is above your usual level, but not enough for a color.</td>
    <td>Nothing.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-busy-dark.png"><img src="docs/states/gpu-busy-light.png" width="300" alt="Busier than usual, 55%, in orange"></picture></td>
    <td>The GPU has clearly more work than usual.</td>
    <td>Look at the first app in the menu: it uses the most. If you know why, all is fine.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-very-busy-dark.png"><img src="docs/states/gpu-very-busy-light.png" width="300" alt="Much busier than usual, 96%, in red"></picture></td>
    <td>The GPU has almost no room left, for example in a game.</td>
    <td>If this is a game, all is fine. If not, look at the first app in the menu.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-measuring-dark.png"><img src="docs/states/gpu-measuring-light.png" width="300" alt="Measuring, 11%"></picture></td>
    <td>Norm has just started, or the screen was off. There is no color yet.</td>
    <td>Wait 30 seconds.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-first-hour-dark.png"><img src="docs/states/gpu-first-hour-light.png" width="300" alt="Not busy, 5%"></picture></td>
    <td>In the first hour, Norm doesn't know your usual level yet. The dashed line is a guess: 20%.</td>
    <td>Use your Mac as always.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-first-hour-busy-dark.png"><img src="docs/states/gpu-first-hour-busy-light.png" width="300" alt="Busy, 55%, in orange"></picture></td>
    <td>The first hour, and the GPU is clearly above the guess.</td>
    <td>Look at the first app in the menu.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/gpu-first-hour-very-busy-dark.png"><img src="docs/states/gpu-first-hour-very-busy-light.png" width="300" alt="Very busy, 96%, in red"></picture></td>
    <td>The first hour, and the GPU has almost no room left.</td>
    <td>Look at the first app in the menu.</td>
  </tr>
</table>

### Memory

<table>
  <tr>
    <th width="326">You see</th>
    <th>It means</th>
    <th>What you can do</th>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/memory-normal-dark.png"><img src="docs/states/memory-normal-light.png" width="300" alt="Normal, 11.8 GB free"></picture></td>
    <td>There is enough memory for all apps.</td>
    <td>Nothing.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/memory-little-dark.png"><img src="docs/states/memory-little-light.png" width="300" alt="Normal, 1.8 GB free"></picture></td>
    <td>Less than 4 GB are free, but macOS says that this is fine: it makes room when an app needs it.</td>
    <td>Nothing.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/memory-tight-dark.png"><img src="docs/states/memory-tight-light.png" width="300" alt="Memory is tight, 0.3 GB free, in orange"></picture></td>
    <td>macOS works hard to make room. It makes memory smaller (Compressed) and moves some of it to the disk.</td>
    <td>Quit the app that the menu names, if you don't need it now.</td>
  </tr>
  <tr>
    <td><picture><source media="(prefers-color-scheme: dark)" srcset="docs/states/memory-full-dark.png"><img src="docs/states/memory-full-light.png" width="300" alt="Memory is full, 0.4 GB free, in red"></picture></td>
    <td>There is almost no room left, so your Mac can get slow.</td>
    <td>Save your work, and quit the app that the menu names.</td>
  </tr>
</table>

## How Norm measures

### An average of 30 seconds

Every Mac is very busy for a moment now and then, for example when an app opens. That is normal. So the numbers, the
colors and the apps of the CPU and the GPU are the average of the last 30 seconds.

| A short peak | Long work |
|---|---|
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/rules/short-peak-dark.png"><img src="docs/rules/short-peak-light.png" width="380" alt="The graph has one high, thin peak, and everything stays blue"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/rules/long-work-dark.png"><img src="docs/rules/long-work-light.png" width="380" alt="The graph is high for more than a minute. Its first part is blue, and then it is orange"></picture> |
| You see the peak in the graph, but the color stays normal. | After some seconds, the graph and the icon turn orange. |

### Your usual level

What is normal is different for each person: some Macs are at 10% all day, others at 50%. So Norm learns what is normal
for you:

1. Norm saves how busy the CPU and the GPU were in each minute.
2. It finds the level that 9 of 10 minutes stay below. This is your usual level. One very busy minute doesn't change it.
3. It uses the last 168 hours with the screen on. That is about a month of work, so the level slowly follows what you
   do.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/rules/usual-level-dark.png">
    <img src="docs/rules/usual-level-light.png" width="480" alt="Ten bars for ten minutes. Nine are below a dashed line at 20%, your usual level. One busy minute is at 95%">
  </picture>
</p>

In the first hour, Norm doesn't know you yet. It guesses 20%, and the menus say so. Your usual level is never below 10%:
otherwise, a quiet Mac would turn orange for a little work.

### Orange and red

The colors start above your usual level. The room between this level and 100% decides where: orange starts after a
quarter of this room, and red after three quarters.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/rules/colors-dark.png">
    <img src="docs/rules/colors-light.png" width="600" alt="With a usual level of 10%, orange starts at 33% and red at 78%. With 20%, it is 40% and 80%. With 50%, it is 63% and 88%">
  </picture>
</p>

For example, your usual level is 20%. The room up to 100% is 80%. A quarter of it is 20%, so orange starts at 40%. Three
quarters of it are 60%, so red starts at 80%.

### Memory

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/states/memory-little-dark.png">
    <img src="docs/states/memory-little-light.png" width="380" alt="The colored bar in the menu of the memory, and the list of its parts with their sizes">
  </picture>
</p>

| In the menu | What it is |
|---|---|
| App Memory | What your apps use |
| Compressed | What macOS has made smaller, so that more fits in |
| Wired: macOS | What macOS needs itself. It must stay as it is |
| Wired: GPU | The same for the GPU, for example for a game or an AI model |
| Hardware | What the hardware of your Mac keeps for itself |
| Cached Files | Copies of files, so that macOS can open them faster. When an app needs the room, macOS throws them away |
| Unused | There is nothing in it |
| On the disk | What didn't fit in. macOS has moved it to the disk (swap). A little of it is normal |

**Free** is what your apps can still get: Cached Files and Unused together.

The color doesn't depend on this number. macOS says itself if the memory is enough, and Norm shows its answer. So a
small number can be normal.

### How often the numbers change

Each look at the numbers needs a little power. So on battery, the icons change less often. An open menu always changes
every second:

| | Icons in the menu bar | Open menu |
|---|:---:|:---:|
| | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/rules/closed-dark.png"><img src="docs/rules/closed-light.png" width="260" alt="The menu bar with the three icons of Norm"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/menus/cpu-dark.png"><img src="docs/menus/cpu-light.png" width="130" alt="An open menu of Norm"></picture> |
| On the power adapter | Every second | Every second |
| On battery | Every 2 seconds | Every second |
| In Low Power Mode (System Settings > Battery) | Every 4 seconds | Every second |
| The screen is off, or another user works on the Mac | They stop | – |

- **After a stop,** the graphs start again, because Norm didn't measure in the meantime. Your usual level stays.
- **The number of the free memory** changes at most every 5 seconds, so that it doesn't flicker.
- **The lists of apps** need the most power. While the menus are closed, Norm updates them every 10 seconds, or every 12
  seconds in Low Power Mode. So they are ready when you open a menu.

## Compared with Activity Monitor

Activity Monitor is Apple's app for the same numbers. It is on every Mac, in Applications > Utilities. Both apps measure
the same, but they show it in different ways. So the numbers can be different, and both are right.

| You want to know | In Norm | In Activity Monitor |
|---|---|---|
| Is my Mac clearly busier than usual? | The icon turns orange or red | It doesn't tell you |
| How busy is the whole CPU? | The number at the top of the menu | "System" and "User" at the bottom of the window, added together |
| How much of the CPU does an app use? For example, it fills 3 of 12 cores:<br><picture><source media="(prefers-color-scheme: dark)" srcset="docs/icons/cpu-three-cores-dark.png"><img src="docs/icons/cpu-three-cores-light.png" width="144" alt="CPU icon with 3 full columns of 12"></picture> | **25%**, because 3 is a quarter of 12. The whole CPU is 100% | **300%**, because each full core counts as 100%. The whole CPU is 1200% |
| Which app is it? | One line for each app, with everything that belongs to it | One line for each process. An app like Safari can have many of them |
| How fast do the numbers change? | Slowly: they are the average of the last 30 seconds | Fast: there is a new number every 5 seconds, so they jump |
| Is there enough memory? | The free memory is normal, orange or red | "Memory Pressure" is green, yellow or red |
| How much memory is on the disk, because there was no room? | "On the disk" | "Swap Used" |
| How much memory do macOS and the GPU hold? | "Wired: macOS" and "Wired: GPU" | "Wired Memory" |

## Help and updates

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/help-dark.png">
    <img src="docs/help-light.png" width="400" align="middle" alt="The window How Norm Works, with the icons in their normal colors, in orange and in red">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/update-dark.png">
    <img src="docs/update-light.png" width="400" align="middle" alt="The update window: the new version, a list of what changed, and the buttons Later and Update">
  </picture>
</p>

- **How Norm Works** explains the icons, their colors and the numbers.
- **Check for Updates…** shows what changed since your version, and you decide. All changes are in the
  [changelog](CHANGELOG.md).

## Start again with a new usual level

You rarely need this: your usual level follows your work by itself. But this takes some weeks. When your work has
changed a lot and you don't want to wait, let Norm forget the old level:

1. Click an icon of Norm and choose "Quit Norm".
2. Paste this line in Terminal and press Return. It deletes what Norm has learned:

   ```sh
   defaults delete io.github.dmh.norm
   ```

3. Open Norm again. It is in the folder Applications in your home folder: in the Finder, choose Go > Home.

Then Norm learns for an hour, as after the installation.

## Remove Norm

1. Click an icon of Norm. If "Start at Login" has a check mark, click it to turn it off.
2. Click an icon again and choose "Quit Norm".
3. In the Finder, choose Go > Home, open the folder Applications and move Norm to the Trash.
4. To delete what Norm has learned too, paste the line `defaults delete io.github.dmh.norm` in Terminal and press
   Return.

---

License: [MIT](LICENSE)
