## ZX-MultiSound
Sound card for ZX Spectrum (NemoBus).

[![photo](images/revA.small.webp)](images/revA.webp)

[![photo](images/revA-side.small.webp)](images/revA-side.webp)

### Tech specs
* TurboSound FM (2xYM2203)
* General Sound (16MHz, 1024Kb of RAM)
* SAA1099 (use port #FF/#1FF to access SAA chip, write #F7/#FF to #FFFD port to enable/disable SAA)
* SounDrive (ports #0F, #1F, #4F, #5F)
* Covox (port #FB)
* Beeper (port #FE) — [Mixer modification guide](docs/beeper-mod.png)
* MIDI synthesizer (controlled via YM(AY) chip - compatible with ZX Spectrum 128K / ZXUNO)
* Low profile PCB: 170x64mm
* 5V and 12V power required
* 4x 1-bit digital DACs for GS and SounDrive

### DIP switch SW1
The switches control access to the corresponding ZX I/O ports:

| Switch | Function                                | Open (OFF) | Closed (ON) |
| ------ | --------------------------------------- | ---------- | ----------- |
| 1      | TurboSound FM (YM2203) and MIDI control | Enabled    | Disabled    |
| 2      | SAA1099                                 | Enabled    | Disabled    |
| 3      | General Sound                           | Enabled    | Disabled    |
| 4      | SounDrive                               | Enabled    | Disabled    |
| 5      | Covox and beeper                        | Enabled    | Disabled    |

If SW1 is left unpopulated, all devices are enabled by default (equivalent to all switches set to OFF).

### Changelog & current status
* Rev.A - first release. Please note the [errata](pcb/rev.A/ERRATA.txt);
* Rev.A1 - fixed known rev.A issues. Please note the [errata](pcb/rev.A1/ERRATA.txt).
* Rev.A2:
    * Fixed Z80 clocking - added buffer;
    * Fixed 3.5mm jack footprint swapped left-right channels;
    * Fixed misplaced R20 and R34 labels on silkscreen;
    * 74LVC1G125DB replaced by 74AHCT1G125DB;
    * C3,C5,C17,C18 slightly moved left;
    * Added ledge on edge connector;
    * Improved SAM2695 footprint for hand soldering.
Sound card has been tested only with ZX Evolution. You can use it with another computer at your own risk.

### Related projects
* Turbo Sound FM - [link](http://www.nedopc.com/TURBOSOUND/ts-fm.php)
* ZXM-SoundCard - [link](http://micklab.ru/My%20Soundcard/ZXMSoundCard.htm)
* ZXM-GeneralSound - [link](http://micklab.ru/My%20Soundcard/ZXMGeneralSound.htm)
* NeoGS - [link](http://www.nedopc.com/gs/ngs.php)
