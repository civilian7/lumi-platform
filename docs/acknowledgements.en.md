# Acknowledgements

## The story of the name

In Joseon Korea, news from the frontier reached the capital, Hanyang, by fire. A beacon on a hilltop sent smoke by day and
flame by night; the next hill saw it and lit its own. Five routes of beacons crossed the country, and all of them
ended at one place: the beacon on Namsan (Mongmyeoksan) in Hanyang, today's Seoul. Namsan's tower stands beside it today.

**lumi** comes from the Latin *lumen*, light: the light that carried word from hill to hill, as I hope this tool
carries intent from code to screen, from the one who writes a program to the one who uses it. The first release's
codename, **hanyang** (Seoul's name in Joseon), is where those lights met.

Delphi was named for the temple at Delphi, where people went to ask the oracle. Delphi is where you go for an
answer; Namsan is where the news comes in, carried by light.

Later releases take their codenames, in turn, from where the five beacon routes began: Gyeongheung, Dongnae,
Ganggye, Uiju, Suncheon.

## The icon

lumiStudio's icon is a portrait of Blaise Pascal (1623-1662). When Niklaus Wirth released a new programming language in
1970, he named it after this French mathematician, and that language is the Pascal that Delphi and lumiStudio use. At
nineteen, in 1642, Pascal built the Pascaline, a calculator that added and subtracted with gears, to help his father
with the tax accounts that weighed on him. He made a machine that took work off people's hands, so he is the face of
a tool for making business programs.

## Why I am making it

I have used Delphi for more than 31 years, from the beta of Delphi 1.0 to this day. Through my whole career as a
developer, Delphi is how I married, raised my children and lived well.

After its creator left and Borland fell, Delphi went into decline. As someone who has spent a lifetime with it,
that has always saddened me.

Once I could not have imagined it, but with the help of AI (Claude) I set out to build a development tool myself.
We have a fine compiler in Free Pascal, and on it I found the paths that Unleashed Pascal and MoonCompiler had
already opened. On that ground I ported the components I had been building in Delphi to sell as commercial products.

This is not a copy of Delphi. It keeps what Delphi does well and takes this chance to clear away its long-standing
ailments. Delphi began on a 16-bit operating system and still carries the limits of that start, so lumiStudio is
not fully compatible with it.

It supports one operating system: 64-bit Windows. There is no reason to use 32 bits today, and I do not know much
about operating systems other than Windows.

For now it does not aim to be a general-purpose tool for everything. Its first goal is to make the business
systems built in Delphi and running today easy to keep improving.

시골프로그래머

## Thanks to these projects

lumiStudio could not have been made without these projects.

| Project | Used for |
|---|---|
| [Free Pascal](https://www.freepascal.org) | The compiler and the run-time library |
| [Unleashed Pascal](https://github.com/unleashedpascal/compiler), [MoonCompiler](https://github.com/Moonbot-Tech/MoonCompiler) | Free Pascal with modern syntax and Delphi compatibility: the compiler |
| [CivetWeb](https://github.com/civetweb/civetweb) | HTTP and WebSocket server (sc_httpserver.dll) |
| [ThorVG](https://www.thorvg.org) | Lottie animations (sc_thorvg.dll) |
| merman | Diagrams (sc_mermaid.dll) |
