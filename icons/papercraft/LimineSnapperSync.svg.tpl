<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Limine Snapper Restore</title>
  <desc>A dark system plate with a circular rewind arrow in the main color around a stacked snapshot highlight, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <rect x="88" y="88" width="336" height="336" rx="44" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="88" y="88" width="336" height="336" rx="44" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <!-- Circular snapshot restore arc. -->
    <path d="M156 218A108 108 0 1 1 174 328" fill="none" stroke="{{ icon_shadow }}" stroke-width="26" stroke-linecap="round" transform="translate(0 8)"/>
    <path d="M156 218A108 108 0 1 1 174 328" fill="none" stroke="url(#main)" stroke-width="26" stroke-linecap="round"/>
    <!-- Arrowhead. -->
    <path d="M114 204L162 238L182 180Z" fill="{{ icon_shadow }}" transform="translate(0 6)"/>
    <path d="M114 204L162 238L182 180Z" fill="url(#main)"/>
    <!-- Snapshot stack at center. -->
    <rect x="218" y="218" width="84" height="22" rx="11" fill="{{ icon_paper }}"/>
    <rect x="218" y="252" width="84" height="22" rx="11" fill="{{ icon_mark }}"/>
    <rect x="218" y="286" width="58" height="22" rx="11" fill="{{ icon_ink }}"/>
  </g>
</svg>
