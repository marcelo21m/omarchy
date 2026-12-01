<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Battle.net</title>
  <desc>Three orbiting arcs interlocking around a glowing center in the main color, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(0 8)" fill="none" stroke="{{ icon_shadow }}" stroke-width="26" stroke-linecap="round">
      <ellipse cx="256" cy="256" rx="164" ry="74" transform="rotate(-30 256 256)"/>
      <ellipse cx="256" cy="256" rx="164" ry="74" transform="rotate(30 256 256)"/>
      <ellipse cx="256" cy="256" rx="164" ry="74" transform="rotate(90 256 256)"/>
    </g>
    <g fill="none" stroke="url(#main)" stroke-width="26" stroke-linecap="round">
      <ellipse cx="256" cy="256" rx="164" ry="74" transform="rotate(-30 256 256)"/>
      <ellipse cx="256" cy="256" rx="164" ry="74" transform="rotate(30 256 256)"/>
      <ellipse cx="256" cy="256" rx="164" ry="74" transform="rotate(90 256 256)"/>
    </g>
    <circle cx="256" cy="256" r="46" fill="{{ icon_shadow }}" transform="translate(0 6)"/>
    <circle cx="256" cy="256" r="46" fill="{{ icon_paper }}"/>
    <circle cx="256" cy="256" r="22" fill="{{ icon_mark }}"/>
  </g>
</svg>
