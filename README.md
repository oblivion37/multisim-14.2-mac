<div align="center">

<img src="docs/icon.png" width="128" alt="">

# Multisim 14.2 for Mac

NI Multisim 14.2 on Macs with Apple silicon.<br>
The last version with the 8051, 8052 and PIC microcontrollers.

<img src="https://img.shields.io/badge/macOS-15_or_newer-2F8F95?logo=apple&logoColor=white" alt="macOS 15 or newer"> <img src="https://img.shields.io/badge/chip-M1_or_newer-2F8F95" alt="M1 or newer"> <img src="https://img.shields.io/badge/licence-GPL_v3-2F8F95" alt="GPL v3">

<a href="https://github.com/oblivion37/multisim-14.2-mac/releases/latest/download/Multisim-14.2-for-Mac.dmg"><img src="docs/download.svg" width="300" alt="Download for Mac"></a>

</div>

<p align="center"><img src="docs/multisim.png" width="860" alt="An 8051 circuit running in Multisim 14.2 on a Mac"></p>

> [!NOTE]
> This is an unofficial project, not made or supported by NI. The app downloads Multisim (Education Edition) from NI's website and installs it. You need your own licence from NI, or you can use their 7-day trial.

## Requirements

| Mac | macOS | Free space |
| :-: | :-: | :-: |
| M1 or newer, Intel Macs don't work | 15 or newer | 18 GB |

## Install

<table>
<tr>
<td width="45%">

**1. Drag it to Applications**

[Download the DMG](https://github.com/oblivion37/multisim-14.2-mac/releases/latest/download/Multisim-14.2-for-Mac.dmg), open it and drag Multisim 14.2 to Applications.

</td>
<td><img src="docs/step-1.png" alt="The DMG window"></td>
</tr>
<tr>
<td>

**2. Open it**

macOS blocks the app the first time, because it isn't signed with a paid Apple developer account. Click Done. Then go to System Settings > Privacy & Security, scroll down, click Open Anyway and confirm. macOS asks for this once for every new version.

</td>
<td><img src="docs/step-2.png" alt="The Open Anyway button in System Settings"></td>
</tr>
<tr>
<td>

**3. Install Multisim**

Accept the licence terms and click Install. The app downloads Multisim and sets it up. This takes 10 to 20 minutes plus the download. Then click Open Multisim. On macOS 15 and 26, macOS may ask for your password once to install Apple's Rosetta.

</td>
<td><img src="docs/step-3.png" alt="The setup window"></td>
</tr>
</table>

When Multisim starts for the first time:

- macOS asks for access to your Documents and Desktop folders. Click Allow, or Multisim can't open and save files there.
- macOS may also ask about devices on your local network, sometimes already during the installation. Only a network licence needs this, so you can click Don't Allow.
- macOS may turn on Game Mode, because Wine is registered as a game. This does no harm, and you can turn it off in the menu bar.
- NI's licence window opens. Click Activate if you have a licence. For the trial, click Evaluate and then No.

## 8051 and PIC

Before you run a new circuit with a microcontroller, go to Simulate > Analyses and simulation > Interactive Simulation, tick Maximum time step (TMAX) and enter `0.01`. Otherwise it runs more than 200 times slower. If the circuit also has AC signals, use a smaller value. Multisim saves the setting with the circuit.

You can write programs in assembly or C. The compilers are already installed. To try an example, open File > Open samples > MCU > 805x samples > BlinkingLights.

## Update

Close Multisim, [download the new version](https://github.com/oblivion37/multisim-14.2-mac/releases/latest/download/Multisim-14.2-for-Mac.dmg), drag it to Applications and choose Replace. Your circuits, settings and licence stay.

## Uninstall

<table>
<tr>
<td width="45%">

1. Close Multisim, hold the Option key (⌥) and open Multisim 14.2 from Applications.
2. Click Uninstall.

This removes Multisim, everything it installed and the app itself. Your circuits in Documents stay. So does Apple's Rosetta, because other programs may use it.

</td>
<td><img src="docs/uninstall.png" alt="The window with the Uninstall button"></td>
</tr>
</table>

## Report a problem

1. Click Create Report in the error window. If you don't see that button, hold the Option key (⌥) and open Multisim 14.2 again. Multisim can stay open.
2. [Open an issue](https://github.com/oblivion37/multisim-14.2-mac/issues/new/choose), say what you did and what went wrong, and drag the report into it.

This works for problems with the installation and for problems while you use Multisim.

The report is one text file about Multisim and nothing else. It contains your macOS version, your Mac model, the installation log and the messages from Multisim, which can mention parts of your circuit. Your name, the name of your Mac and the names of your files are taken out. Issues are public, so read the report before you send it.

## Security

Multisim 14.2 has [security holes](https://www.ni.com/en/support/security/available-critical-and-security-updates-for-ni-software/improper-input-validation-causes-memory-corruption-vulnerabilities-in-circuit-design-suite.html) that NI only fixed in version 14.3.2. A manipulated symbol file (.sym) can run harmful code when you open it, so only open Multisim files from people you trust.

## How it works

Multisim is a Windows program, so the app runs it with [MetalSharp Wine](https://github.com/metalsharp/MetalSharp-Wine). On macOS 15 and 26, Wine needs Rosetta, and the app installs that too if your Mac doesn't have it. The installation is done by [setup.sh](app/Resources/setup.sh), which checks the SHA-256 of every download. [multisim-fixes.cs](app/Resources/multisim-fixes.cs) corrects a few windows that Wine doesn't show properly and speeds up simulations. It also raises the tolerance ABSTOL from 1e-12 to 1e-10 for interactive simulations if the circuit doesn't have its own value, because circuits with several LEDs can freeze otherwise. [NOTICE.md](NOTICE.md) lists what is downloaded and from where.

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

[GPL v3](LICENSE) or later, without any warranty. The programs that the app downloads have their own licences. Multisim is a trademark of National Instruments. This project is not affiliated with, endorsed by, or sponsored by National Instruments.
