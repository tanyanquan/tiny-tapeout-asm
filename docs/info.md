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

The randomness comes from a counter that steps through the foods 12 million
times a second. Whatever it holds at the instant switch 8 goes off becomes the
pick, and nobody can time a switch that precisely.

There is no picture memory on the chip. The LCD driver streams the whole
screen over SPI about 26 times a second, and for every pixel the `screen`
module works out its colour from the current mode, the food, and the built-in
pixel art and 5x7 font in `assets.v`.

The screen start-up commands are taken from Muse Lab's open-source example for
the PMOD-LCD-0.96 module (github.com/wuxx/icesugar), with a software reset added
at the start.

## How to test

1. Plug a Muse Lab PMOD-LCD-0.96 (or any ST7735S 160x80 module wired the same
   way) into the **output** Pmod header, in the top row (pins 1-6).
2. Select the project and set the clock to 12 MHz. Reset it. After about half
   a second the screen shows a padlock.
3. Set switches 1-7 to the secret code in binary (switch 1 = 1, switch 2 = 2,
   switch 3 = 4 ... switch 7 = 64). The screen unlocks.
4. Flip switch 8 on, wait a moment, flip it off, and see what's for dinner.

## External hardware

Muse Lab PMOD-LCD-0.96: 0.96" IPS LCD, 160 x 80, ST7735S, 6-pin Pmod
(pin 1 CS, pin 2 MOSI, pin 3 D/C, pin 4 SCK, pin 5 GND, pin 6 3.3 V).
