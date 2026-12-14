# Third-party notices

The text-mode decision function and underscore layer-tag grammar in penpot/exporter.js are adapted from figrbx by its contributors. The native-group and optional controller designs were also informed by that project. Additional notices follow below.

Source: https://github.com/thynomex/figrbx
Reviewed revision: 777d76b98f243acc00d92f2b46f5a0cacc146e36

MIT License

Copyright (c) 2026 figrbx contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Smoothed corner geometry

The cubic/arc corner geometry in `penpot/corners.js` is adapted from Supercorner's Luau port of figma-squircle. The browser rasterization, restricted surface eligibility and importer integration are specific to Penpot Bridge. No Supercorner runtime is installed in the user's game.

Sources: https://github.com/cameronpcampbell/supercorner (reviewed revision 22ff6f16e060e1d477055c898421b172591ff23e) and https://github.com/phamfoo/figma-squircle

MIT License

Copyright (c) 2026 Cameron P Campbell

Copyright (c) 2021 Tien Pham

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Additional design references

Native layout mapping was informed by https://github.com/lopi-py/figblox, and the import validation approach by https://github.com/xtrair/figma-to-roblox-ui. No implementation code from these projects is included. No code was copied from the repositories without a license identified during review.

[Figlo](https://github.com/astrorehan/figlo) was reviewed during image optimization research. Penpot Bridge uses its own transparent-edge crop and does not include Figlo code.

## Bundled Node.js runtime

The portable Windows helper includes [Node.js](https://nodejs.org/). Its license and third-party notices are included in the Windows ZIP at `runtime/NODE-LICENSE.txt`.
