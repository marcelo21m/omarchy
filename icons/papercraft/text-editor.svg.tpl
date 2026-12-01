<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Text Editor</title>
  <desc>A dark code sheet with muted lines and a bold diagonal pencil in the main color and highlight, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- Document body. -->
    <rect x="92" y="88" width="280" height="336" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="92" y="88" width="280" height="336" rx="22" fill="{{ icon_paper }}"/>
    <!-- Text lines. -->
    <rect x="128" y="132" width="144" height="20" rx="10" fill="{{ icon_ink }}"/>
    <rect x="128" y="176" width="204" height="16" rx="8" fill="{{ icon_ink }}" opacity=".65"/>
    <rect x="128" y="212" width="180" height="16" rx="8" fill="{{ icon_ink }}" opacity=".65"/>
    <rect x="128" y="248" width="140" height="16" rx="8" fill="{{ icon_ink }}" opacity=".55"/>
    <rect x="128" y="284" width="108" height="16" rx="8" fill="{{ icon_ink }}" opacity=".55"/>
    <!-- Angled pencil overlapping the lower-right corner. -->
    <g transform="translate(0 8)">
      <path d="M358 188L416 246L294 368L228 386L246 320Z" fill="{{ icon_shadow }}"/>
    </g>
    <path d="M358 188L416 246L294 368L228 386L246 320Z" fill="url(#main)"/>
    <path d="M342 204L374 172Q388 158 402 172L428 198Q442 212 428 226L396 258Z" fill="{{ icon_mark }}"/>
    <path d="M246 320L294 368L228 386Z" fill="{{ icon_body }}"/>
    <path d="M236 356L258 378L228 386Z" fill="{{ icon_ink }}"/>
  </g>
</svg>
