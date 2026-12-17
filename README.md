<p align="center">
  <a href="https://git.io/typing-svg"><img src="https://readme-typing-svg.demolab.com?font=Silkscreen&size=75&duration=4000&pause=1500&color=c47c4f&background=f0c997&center=true&vCenter=true&width=567&height=150&lines=RUMDA" alt="Typing SVG" /></a>
  <br/>
  <img src="https://img.shields.io/badge/HYPRLAND%20-%20WM?style=for-the-badge&label=WM&labelColor=%23a1694d&color=%23f2bc88" />
  <img src="https://img.shields.io/badge/QUICKSHELL%20-%20BAR?style=for-the-badge&label=BAR&labelColor=%23a1694d&color=%23f0c997" />
  <img src="https://img.shields.io/badge/NEOVIM%20-%20NEOVIM?style=for-the-badge&label=EDITOR&labelColor=%23a1694d&color=%23dba380"/>
  <img src="https://img.shields.io/badge/ZSH%20-%20SHELL?style=for-the-badge&label=SHELL&labelColor=%23a1694d&color=%23f0bb90"/>
  <br/>
  <a href="https://discord.com/users/1268561493893320795">
    <img src="https://img.shields.io/badge/Discord-%23F0C997.svg?style=for-the-badge&logo=discord&logoColor=white" />
  </a>
</p>

> [!IMPORTANT]
>
> Contact me on [discord](https://discord.com/users/1268561493893320795) for any questions or help
>
> Built over the goat'ed Amadeus: https://github.com/xfcasio/amadeus
>
> wanna try Rumda?
> see [installation](#installation-fedora).
>
> **for advanced config and some issues**, [check this](#config)
> 
> you can also check: [Gallery](#gallery)  -  [Keybinds](#keybinds) - [Misc](#misc)
>
>
> Note: I use Fedora. The rice could work on other distros fine, but parts of it will not be up-to-date with their package versions. You can try to contact me for help in that case.


## Gallery


![1](pictures/A.png)
![1](pictures/B.png)


![newBarThingy](pictures/barArt.png)

| ![darkPixel](pictures/dark.png)  | ![lightPixel](pictures/lightPixel.png)    |
| -------------------------------- | ------------------------------- |

![thunar](pictures/thunar.png)
![discord](pictures/discord.png) 
![lightdashboard](pictures/darkPixel.png)



### old pistachio theme available in installer

  <details>
  <summary>Rumda-pistachio</summary>

  ![1](pictures/1.png)
  ![image1](pictures/discordl.png)  
  ![image3](pictures/4.png)  
  ![image4](pictures/triplewindows.png)
 </details>


---



## Installation (Fedora)

> [!NOTE]
> If you're on Fedora, you could let my installer get all the packages automatically.
>


> [!CAUTION]
> \[don't delete or change the position of the repo after using the following command\]
>
> Use this one-liner to clone and install:
>

```bash
cd ~/.config && git clone --depth=1 https://github.com/hexonide/rumda && cd rumda && chmod +x install.sh && ./install.sh
```
and you'll be done!



---
---
---



## For other distros

> In case you're on a different distro, or you want to do it manually, or in case a package fails to install, here are the names:


```
hyprland quickshell rofi alacritty awww thunar neofetch swappy grim zathura yazi jetbrains-mono-fonts hyprpicker neovim \
kitty  nautilus  btop bpytop obs-studio slurp xdg-desktop-portal-hyprland wl-clipboard git\
 jq lz4-devel lua python3 brightnessctl playerctl wpctl pipewire wireplumber
```

Recommended:
```
Firefox toolbar theme by Looma: https://addons.mozilla.org/en-US/firefox/addon/rumda/ 
Nvchad (cleanly manage your themes)
borders-plus-plus hyprland plugin (for the double borders)
And lastly, something to setup the custom discord theme.
```

> you can also edit the install.sh file to only install replace the configs you want, by making some vars at the top = false.
> and you can edit it to install the old pistachio theme, though it's unmaintained, so I don't recommend that.


## Keybinds

**Note:** to switch between different 'flavours' hit the internet module on the bar (cat face above the power button)

| **Keys**                     | **Description**             |
| ---------------------------- | --------------------------- |
| `$mainMod + W`               | Open Firefox                |
| `$mainMod + Enter`           | Open terminal               |
| `$mainMod + R`               | Launch app menu             |
| `$mainMod + F`               | Open file manager           |
| `$mainMod + S`               | Full screen screenshot      |
| `$mainMod + G`               | Toggle compact look         |
| `$mainMod + shift + S`       | screenshot a region         |
| `$mainMod + alt + shift S`   | screenshot region + edit    |
| `$mainMod + C`               | Close focused window        |
| `$mainMod + M`               | Exit Hyprland               |
| `$mainMod + V`               | Toggle floating mode        |
| `$mainMod + P`               | Toggle pseudo layout        |
| `$mainMod + L`               | Lock screen                 |
| `$mainMod + shift + T`       | OCR into clipboard          |
| `$mainMod + Shift + Alt + Q` | Force kill window           |
| `$mainMod + Alt + Arrows`    | Move focus between windows  |
| `$mainMod + Shift + [0–9]`   | Move window to workspace    |
| `$mainMod + Scroll / Arrows` | Switch workspace scroll     |
| `$mainMod + up/down arrows`  | Move or resize window       |
| `XF86Audio / F-keys`         | Volume and media control    |
| `$mainMod + TAB`             | Toggle Rumda dashboard      |
| `$mainMod + ;`               | Shrink split ratio          |
| `$mainMod + ' `              | Grow split ratio            |
| `$mainMod + Alt + Space`     | Float/tile                  |
| `$mainMod + D`               | Maximize window             |
| `$mainMod + Shift + C`       | Color picker                |
| `Ctrl + Alt + R`             | Start OBS recording         |
|**note:**                     | mainmod =      `Super`      |





---
## misc



### themeswitch, dashboard and lockscreen

![themeswitch](/pictures/showcase2.gif)

---
## config


> [!NOTE]
> Configuring your own changes in the rice & possible issues

<details>
<summary>Things that may cause issues</summary>

        
> If something isn't working, make sure you have installed quickshell, hyprland, awww, and other dependencies correctly. it could also be that you're missing one of the recommended dependencies [here](#for-other-distros).
>
> 
>
> you can go to rumda/common/quickshell/shared/Common.qml to change things like dashboard pfp, github account name (for the dashboard), as well as default bar theme. 
>
>MORE IMPORTANTLY if your dashboard has weird sizes because of the difference between my screen size and yours, you can tweak the dashboardWidth / height values in that same Common.qml file.
>
> 
</details>



<details>
<summary>Basic configuration</summary>

> you can go to rumda/common/quickshell/light/config/Colors.qml to edit colors, same goes for .../dark/config/Color.qml
> 
> I don't recommend messing with them *too much* though
>
</details>



<details>
<summary>configuring further</summary>

> it would be better to make changes in the rumda dir itself, as the files at .config are just symlinked to there.
> you can then use any of the theme scripts in rumda/scripts/ to push your updates into place, in case they didn't
> get pushed there on their own. Please open an issue here if you need further guidance.
</details>



[☕ Support this project](https://paypal.me/0xAmmen)


[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/G8N029S3ZS)

Copyright (C) 2026 hexonide
This project is licensed under GPL-3.0-or-later.
See LICENSE.
