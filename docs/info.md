<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

Dinner Roulette decides what to have for dinner, choosing between 12
favourites, and shows it on a 0.96" colour screen (160 x 80 pixels, ST7735S
controller) with a little pixel-art picture of the food and its name.

![Screens](screens.png)

It starts locked, showing a padlock. Setting switches 1-7 to the secret code
unlocks it. Switch 8 then works like the lever on a slot machine: while it is
on, the foods flash past; when it goes off, the roulette slows down and lands
on tonight's dinner, with a blinking border.

The chip synchronizes each switch and checks the code and switch 8 once
per frame, about 36 ms apart. It takes two consecutive matches to unlock
and two consecutive high or low samples to start or stop a spin. This
rejects a single stray sample. If switch 8 is already high at unlock,
the greeting lasts one frame before spinning starts.

The counter advances every clock. The second low sample during a spin
sets the starting food for the slow-down, which advances ten more times
before stopping. With 12 foods, the 435,217 clocks between frames move
the sampled counter ahead by one position modulo 12. All foods are
reachable, and releasing in the same sampling interval gives the same pick.

There is no picture memory on the chip. The LCD driver streams the whole
screen over SPI about 28 times a second, and for every pixel the `screen`
module works out its colour from the current mode, the food, and the built-in
pixel art and 5x7 font in `assets.v`.

The screen start-up commands are taken from Muse Lab's open-source example for
the PMOD-LCD-0.96 module (github.com/wuxx/icesugar), with a software reset added
at the start.

The optional audio output uses two bits of the LCD row counter. At 12 MHz
each tick lasts about 7 ms. The ticks follow the food changes as the wheel
slows. The result plays about 551 Hz for 109 ms, pauses for 36 ms, then
plays about 1103 Hz for 109 ms. A new spin cancels the chime. The lock and
greeting are silent. Changing the clock scales both pitch and game speed.

## How to test

1. With power off, plug a Muse Lab PMOD-LCD-0.96 (or any ST7735S 160x80 module wired the same
   way) into the **output** Pmod header, across **both rows**.
   Check ground and 3.3 V before powering on.
2. Leave the switches off. Select the project and set the clock to 12 MHz. Reset it. After about half
   a second the screen shows a padlock.
3. Set switches 1-7 to the secret code in binary (switch 1 = 1, switch 2 = 2,
   switch 3 = 4 ... switch 7 = 64). The screen unlocks.
4. Turn switch 8 on, then off. With audio connected, listen for the ticks
   slowing down and two rising notes as the result starts blinking. Spin
   again or clear the switches and reset to return to the padlock.

## External hardware

Muse Lab PMOD-LCD-0.96 v1.0 (ST7735S, 160x80 IPS). The first row carries
CS#, MOSI, D/C, SCK, GND and 3.3 V in order. RESET# is opposite SCK on
the second row (J2 contact 4 on the module, output bit 7 on the board).
Using only the first row leaves RESET# disconnected. Outputs 4 through 7
carry separate copies of RESET#. Never wire these outputs together.

[Module schematic](https://github.com/wuxx/icesugar/blob/master/schematic/pmod-lcd-0.96-v1.0.pdf)

For sound, fit a [TT Audio Pmod](https://github.com/MichaelBell/tt-audio-pmod)
on the **bidirectional** header with power off. The chip drives square-wave
audio on `uio[7]` only while enabled. The other seven pins stay inputs.
Leave this header empty for silent operation. Do not attach a QSPI module
here, since bit 7 can select a memory device. Use an amplified audio input,
never a bare speaker directly on the pin.
