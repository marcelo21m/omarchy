<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Docker</title>
  <desc>Docker's container whale seen from the side: stacked cargo containers in the highlight and paper above a whale hull in the main color, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- Stacked containers. -->
    <g fill="{{ icon_shadow }}" transform="translate(0 7)">
      <rect x="216" y="122" width="44" height="40" rx="6"/>
      <rect x="164" y="170" width="44" height="40" rx="6"/>
      <rect x="216" y="170" width="44" height="40" rx="6"/>
      <rect x="268" y="170" width="44" height="40" rx="6"/>
      <rect x="112" y="218" width="44" height="40" rx="6"/>
      <rect x="164" y="218" width="44" height="40" rx="6"/>
      <rect x="216" y="218" width="44" height="40" rx="6"/>
      <rect x="268" y="218" width="44" height="40" rx="6"/>
      <rect x="320" y="218" width="44" height="40" rx="6"/>
    </g>
    <rect x="216" y="122" width="44" height="40" rx="6" fill="{{ icon_mark }}"/>
    <rect x="164" y="170" width="44" height="40" rx="6" fill="{{ icon_paper }}"/>
    <rect x="216" y="170" width="44" height="40" rx="6" fill="{{ icon_mark }}"/>
    <rect x="268" y="170" width="44" height="40" rx="6" fill="{{ icon_paper }}"/>
    <rect x="112" y="218" width="44" height="40" rx="6" fill="{{ icon_paper }}"/>
    <rect x="164" y="218" width="44" height="40" rx="6" fill="{{ icon_mark }}"/>
    <rect x="216" y="218" width="44" height="40" rx="6" fill="{{ icon_paper }}"/>
    <rect x="268" y="218" width="44" height="40" rx="6" fill="{{ icon_mark }}"/>
    <rect x="320" y="218" width="44" height="40" rx="6" fill="{{ icon_paper }}"/>
    <!-- Whale hull and tail fin. -->
    <path d="M74 274H372C384 252 396 236 420 232C428 248 426 266 416 280C432 282 444 290 448 302C434 316 412 320 392 316C366 364 310 392 232 392C142 392 84 352 74 288Z" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <path d="M74 274H372C384 252 396 236 420 232C428 248 426 266 416 280C432 282 444 290 448 302C434 316 412 320 392 316C366 364 310 392 232 392C142 392 84 352 74 288Z" fill="url(#main)"/>
    <circle cx="152" cy="322" r="12" fill="{{ icon_paper }}"/>
    <path d="M126 360Q188 378 264 366" fill="none" stroke="{{ icon_shadow }}" stroke-width="10" stroke-linecap="round" opacity=".3"/>
  </g>
</svg>
