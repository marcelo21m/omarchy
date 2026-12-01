<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Fcitx</title>
  <desc>A sculpted keyboard keycap in the dark body and pale cap carrying a language glyph in the main color and highlight, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" gradientUnits="userSpaceOnUse" x1="164" y1="150" x2="348" y2="332">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- Keycap base. -->
    <rect x="84" y="88" width="344" height="336" rx="40" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="84" y="88" width="344" height="336" rx="40" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <!-- Sculpted key top. -->
    <rect x="114" y="110" width="284" height="270" rx="28" fill="{{ icon_shadow }}" transform="translate(0 6)"/>
    <rect x="114" y="110" width="284" height="270" rx="28" fill="{{ icon_paper }}"/>
    <!-- Language glyph strokes (文) drawn cleanly with rounded caps. -->
    <g fill="none" stroke="url(#main)" stroke-width="22" stroke-linecap="round" stroke-linejoin="round">
      <path d="M256 150V182"/>
      <path d="M164 190H348"/>
      <path d="M306 190C292 252 248 302 178 332"/>
      <path d="M208 214C234 268 278 308 334 332"/>
    </g>
    <!-- Active indicator bar on the key skirt. -->
    <rect x="206" y="394" width="100" height="12" rx="6" fill="{{ icon_mark }}"/>
  </g>
</svg>
