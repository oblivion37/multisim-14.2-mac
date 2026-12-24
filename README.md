<p align="center">
  <img src="docs/icon.png" width="128" alt="">
</p>

<h1 align="center">Multisim 14.2 for Mac</h1>

<p align="center">
  Runs NI Multisim 14.2 on Macs with Apple silicon.<br>
  14.2 is the last version with the 8051, 8052 and PIC microcontrollers. NI removed them in 14.3.
</p>

<p align="center">
  <a href="https://github.com/oblivion37/multisim-14.2-mac/releases/latest/download/Multisim-14.2-for-Mac.dmg"><img src="docs/download.svg" width="300" alt="Download for Mac"></a><br>
  Needs macOS 27 and an M1 or newer
</p>

<p align="center">
  <img src="docs/8051.jpg" width="820" alt="An 8051 circuit running in Multisim 14.2 on a Mac">
</p>

This is an unofficial project, not made or supported by NI. The app does not contain Multisim. It downloads the Education Edition from NI's website and installs it for you. You need your own licence from NI, or you can use their 7-day trial.

## Requirements

- Mac with Apple silicon (M1 or newer). Intel Macs don't work.
- macOS 27 or newer
- 16 GB of free space during the installation, about 9 GB after it
- 2.7 GB download

## Install

1. [Download the DMG](https://github.com/oblivion37/multisim-14.2-mac/releases/latest/download/Multisim-14.2-for-Mac.dmg), open it and drag Multisim 14.2 to Applications.

   <img src="docs/dmg.jpg" width="480" alt="The DMG window">

2. Open Multisim 14.2 from Applications. macOS blocks it the first time, because the app isn't signed with a paid Apple developer account. Click Done, then go to System Settings > Privacy & Security, scroll down, click Open Anyway and confirm. You only have to do this once.

   <img src="docs/open-anyway.jpg" width="480" alt="The Open Anyway button in System Settings">

3. Accept the licence terms and click Install. After the download it takes about 10 minutes.

4. Click Open Multisim.

When Multisim starts for the first time:

- macOS asks for access to your Documents and Desktop folders. Click Allow, or Multisim can't open and save files there.
- macOS may also ask about devices on your local network. Only a network licence needs this, so you can click Don't Allow.
- NI's licence window opens. Click Activate if you have a licence. For the trial, click Evaluate and then No.

## 8051 and PIC

Set the time step before you run a circuit with a microcontroller, otherwise the simulation is very slow. Go to Simulate > Analyses and simulation > Interactive Simulation, tick both boxes and enter:

- Maximum time step (TMAX): `0.001`
- Initial time step (TSTEP): `1e-5`

You can write programs in assembly or C. The compilers are already installed. To try an example, open File > Open samples > MCU > 805x samples > BlinkingLights.

## Problems

- If a window shows its buttons twice, use the lower ones. It's a drawing bug in Wine.
- If Multisim can't open or save files, go to System Settings > Privacy & Security > Files and Folders, turn on the folders for Multisim 14.2 and restart it.
- If the download stops, click Try Again. It continues where it stopped.
- For anything else, [open an issue](https://github.com/oblivion37/multisim-14.2-mac/issues/new) and attach the log. The Show Log button is there when an installation fails, or when you hold the Option key while you open the app. The log contains your Mac user name.

## Uninstall

Hold the Option key while you open Multisim 14.2 and click Uninstall. Then move the app to the Trash. Your files in Documents stay. Anything you saved on drive C is deleted.

## How it works

Multisim is a Windows program, so the app runs it with [MetalSharp Wine](https://github.com/metalsharp/MetalSharp-Wine). The installation is done by [setup.sh](app/Resources/setup.sh), which checks the SHA-256 of every download. [NOTICE.md](NOTICE.md) lists what is downloaded and from where.

To build the app yourself, install Apple's Command Line Tools (`xcode-select --install`) and run:

```bash
git clone https://github.com/oblivion37/multisim-14.2-mac
cd multisim-14.2-mac
./build.sh
```

## Credits

Based on [NI-Multisim-14-for-Linux-and-MacOS](https://github.com/ghepardoman/NI-Multisim-14-for-Linux-and-MacOS) by [Giovanni De Rosa](https://github.com/ghepardoman) and [Lorenzo Pappalardo](https://github.com/Lobbo4). [Joseph Moreno](https://github.com/josephmoresena) added the Apple silicon support. Their project installs Multisim 14.3 and also works on Linux and Intel Macs. What was changed here is listed in [NOTICE.md](NOTICE.md).

It also uses [Wine](https://www.winehq.org), [FEX](https://github.com/FEX-Emu/FEX) and steps from [Winetricks](https://github.com/Winetricks/winetricks).

## Licence

[GPL v3](LICENSE) or later, without any warranty. The programs that the app downloads have their own licences. Multisim is a trademark of National Instruments.
