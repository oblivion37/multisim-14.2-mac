<div align="center">

<img src="docs/icon.png" width="128" alt="">

# Multisim 14.2 for Mac

**NI Multisim 14.2 on a Mac with Apple silicon. Drag, open, install.**
With the MCU module: **8051, 8052 and PIC microcontrollers**, which NI removed in version 14.3.

<a href="https://github.com/oblivion37/multisim-14.2-mac/releases/latest/download/Multisim-14.2-for-Mac.dmg"><img src="docs/download.svg" width="300" alt="Download for Mac"></a>

Apple silicon (M1 or later) · macOS 27 or later · [How to install](#install)

<img src="docs/8051.jpg" width="820" alt="Multisim 14.2 on a Mac: an 8051 microcontroller lights an LED bar in NI's Blinking Lights sample">

</div>

> [!IMPORTANT]
> This is an unofficial project. It is not made, endorsed or supported by NI. It does **not** contain Multisim: it downloads NI's own installer from ni.com. You need a licence from NI to use Multisim. Without one, NI offers a 7-day evaluation.

## Will it work on my Mac?

| | What you need |
|---|---|
| **Mac** | Apple silicon: M1, M2, M3, M4 or later. Macs with an Intel processor do not work. |
| **macOS** | 27 or later |
| **Free space** | 16 GB while it installs, about 9 GB afterwards |
| **Internet** | about 2.7 GB to download, once |

To check your Mac, click the Apple logo in the top left corner of the screen, then **About This Mac**. "Chip" must say Apple M-something, and "macOS" must be 27 or higher.

You do not need anything else. No Terminal, no Homebrew, no Windows.

## Install

1. **[Download Multisim-14.2-for-Mac.dmg](https://github.com/oblivion37/multisim-14.2-mac/releases/latest/download/Multisim-14.2-for-Mac.dmg)**. It goes to your Downloads folder.
2. **Open the file** and drag **Multisim 14.2** onto **Applications**.

   <img src="docs/dmg.jpg" width="480" alt="The disk image window: drag Multisim 14.2 onto Applications">

3. **Open Multisim 14.2** from your Applications folder. The first time, macOS says that it could not verify the app, because this free project has no paid Apple developer certificate. To open it anyway:
   1. Click **Done** in that message.
   2. Open **System Settings > Privacy & Security** and scroll down to **Security**.
   3. Next to "Multisim 14.2 was blocked to protect your Mac", click **Open Anyway**.

      <img src="docs/open-anyway.jpg" width="480" alt="System Settings: the Open Anyway button next to Multisim 14.2">

   4. macOS asks once more. Confirm that you want to open it, with your password or Touch ID if it asks for it.

   You only do this once. If the button is not there, open Multisim 14.2 again, click **Done**, and look again. [Apple explains it here.](https://support.apple.com/102445)
4. **Accept the licence terms and click Install.** It downloads and sets up everything by itself. After the download it takes about 10 minutes, and you can keep using your Mac.

   <img src="docs/setup.jpg" width="480" alt="The setup window">

5. **Click Open Multisim.**

## The first time you open Multisim

- **macOS asks for access to your Documents and Desktop folders.** Click **Allow**. Multisim waits until you answer, and cannot open or save files there without it.
- **macOS may ask whether Multisim can find devices on your local network.** Click **Don't Allow**, unless your school or company gave you a network licence. Multisim looks for licence servers and printers there, and works without it.
- **NI's licence window opens.** Click **Activate** if you have a licence. For the 7-day evaluation click **Evaluate**, then **No**.

From then on, just open Multisim 14.2 like any other app. You can also double-click an `.ms14` file.

## Using the 8051 and PIC

Assembly and C both work. The HI-TECH C compilers are installed for you, unless you turned them off in the setup window.

**Set the time step first, or the simulation crawls:** go to **Simulate > Analyses and simulation > Interactive Simulation**, tick both boxes, and enter

- Maximum time step (TMAX): `0.001`
- Initial time step (TSTEP): `1e-5`

To try it, open one of NI's samples: **File > Open samples > MCU > 805x samples > BlinkingLights**.

## Questions and problems

<details>
<summary><b>Some windows show their buttons twice</b></summary>

Use the lower row. The upper one is a leftover image. It is a drawing glitch in Wine and does no harm.
</details>

<details>
<summary><b>Multisim cannot open or save files in Documents or on the Desktop</b></summary>

macOS is blocking it, usually because **Don't Allow** was clicked. Open **System Settings > Privacy & Security > Files and Folders**, find **Multisim 14.2**, turn the folders on, then quit Multisim and open it again.
</details>

<details>
<summary><b>The download stopped</b></summary>

Click **Try Again**. It continues where it stopped, even after a restart.
</details>

<details>
<summary><b>"Multisim 14.2 is damaged" or it does not open at all</b></summary>

Download the file again from this page only, and check that your Mac meets the requirements above. Then follow step 3.
</details>

<details>
<summary><b>How do I uninstall it?</b></summary>

Hold the **Option** key while you open Multisim 14.2, click **Uninstall…**, then move the app to the Trash. Circuits in your Documents folder are kept. Anything you saved on drive C is deleted, so move it first.
</details>

<details>
<summary><b>What does it install, and where?</b></summary>

- `~/.multisim142`: the Windows environment with Multisim in it
- `~/.multisim-wine`: its own copy of Wine
- `~/Library/Logs/Multisim 14.2 for Mac.log`: the log

Uninstalling removes all three. Wine also keeps a small log of its own in `~/Library/Logs/WineMetalGL`, which you can delete.

Nothing is installed anywhere else, and the setup never asks for your administrator password.
</details>

<details>
<summary><b>Is it safe?</b></summary>

- Every download uses an encrypted connection and is checked against a SHA-256 checksum before it is used. Wine's developer signature is checked as well.
- The downloads come straight from their makers. The one exception is Microsoft's Jet 4.0, which Microsoft no longer offers. It comes from the Internet Archive, and has to match the checksum that Winetricks uses for the original.
- The app is small and its whole source code is in this repository. You can [build it yourself](#build-it-yourself).
- This project collects nothing and sends nothing. Multisim itself is NI's program and contacts NI, for example to activate a licence.
- NI also installs network services for its lab hardware, some of which listen to the whole local network. Multisim does not need them, so they are turned off.
- Multisim 14.2 is from 2019 and Wine is not a sandbox: a Windows program can reach the same files as you. Only open designs from people you trust.
</details>

<details>
<summary><b>Professional edition, Linux, Intel Macs, Multisim 14.3?</b></summary>

This app installs the Education edition of 14.2 on Apple silicon, because that is what has been tested. For Multisim 14.3, Linux and Intel Macs, see [the project this one is based on](https://github.com/ghepardoman/NI-Multisim-14-for-Linux-and-MacOS).
</details>

<details>
<summary><b>Something else is wrong</b></summary>

[Open an issue](https://github.com/oblivion37/multisim-14.2-mac/issues/new) and attach the log. You find it with **Show Log** in the setup window. It contains your user name in file paths, so remove that first if you do not want it to be public.
</details>

## How it works

Multisim is a Windows program. This app runs it with [MetalSharp Wine](https://github.com/metalsharp/MetalSharp-Wine), which translates Windows calls to macOS and Intel code to Apple silicon. On the first start it:

1. downloads Wine from GitHub, Multisim 14.2 from NI, .NET Framework 4 and 4.8 from Microsoft, and Microsoft's Jet 4.0 database engine from the Internet Archive (Microsoft no longer offers it), and checks each file;
2. creates a separate Windows environment and installs .NET in it;
3. installs Multisim with NI's own command-line tool, `nipkg`, and turns off NI's network services;
4. sets up the database engine for Multisim's 53,000 components;
5. creates stand-ins for the Segoe UI fonts, without which NI's licence window has no buttons;
6. installs the HI-TECH C compilers that NI ships with Multisim.

The steps are in [`app/Resources/setup.sh`](app/Resources/setup.sh).

## Build it yourself

You need Apple's Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/oblivion37/multisim-14.2-mac
cd multisim-14.2-mac
./build.sh
```

The app and the disk image are then in the `build` folder.

## Credits and licence

This project is based on **[NI-Multisim-14-for-Linux-and-MacOS](https://github.com/ghepardoman/NI-Multisim-14-for-Linux-and-MacOS)**, the installer for Multisim 14.3 by **[Giovanni De Rosa](https://github.com/ghepardoman)** and **[Lorenzo Pappalardo](https://github.com/Lobbo4)**, with Apple silicon support by **[Joseph Moreno](https://github.com/josephmoresena)**. Thank you! What was changed is listed in [NOTICE.md](NOTICE.md).

It runs on [Wine](https://www.winehq.org), [MetalSharp Wine](https://github.com/metalsharp/MetalSharp-Wine) and [FEX](https://github.com/FEX-Emu/FEX). The .NET steps come from [Winetricks](https://github.com/Winetricks/winetricks).

Free software under the [GNU General Public License v3](LICENSE) or later, **without any warranty**. The programs it downloads have their own licences.

Multisim and NI are trademarks of National Instruments Corporation. Windows and .NET are trademarks of Microsoft. Mac and macOS are trademarks of Apple Inc. They are used here only to say what this project works with.
