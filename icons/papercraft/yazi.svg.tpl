<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Yazi</title>
  <desc>A terminal file-manager duck emblem: a stylized duck head and wing in the main color with a highlight beak on a dark frame, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- Dark terminal frame. -->
    <rect x="88" y="88" width="336" height="336" rx="44" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="88" y="88" width="336" height="336" rx="44" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <!-- Stylized duck silhouette (Yazi). -->
    <path d="M148 334C148 274 188 248 238 248H254V222C232 214 218 194 218 172C218 140 244 116 278 116C312 116 336 140 336 172C336 196 322 216 302 224V250C336 258 362 288 362 328C362 360 336 378 296 378H198C164 378 148 362 148 334Z" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <path d="M148 334C148 274 188 248 238 248H254V222C232 214 218 194 218 172C218 140 244 116 278 116C312 116 336 140 336 172C336 196 322 216 302 224V250C336 258 362 288 362 328C362 360 336 378 296 378H198C164 378 148 362 148 334Z" fill="url(#main)"/>
    <!-- Beak in highlight. -->
    <path d="M332 162H386Q402 162 402 178Q402 194 386 194H328Z" fill="{{ icon_shadow }}" transform="translate(0 6)"/>
    <path d="M332 162H386Q402 162 402 178Q402 194 386 194H328Z" fill="{{ icon_mark }}"/>
    <!-- Eye and wing highlight. -->
    <circle cx="292" cy="164" r="12" fill="{{ icon_body }}"/>
    <circle cx="296" cy="160" r="4" fill="{{ icon_paper }}"/>
    <path d="M196 312Q252 288 312 312Q278 346 218 346Z" fill="{{ icon_paper }}" opacity=".85"/>
  </g>
</svg>
