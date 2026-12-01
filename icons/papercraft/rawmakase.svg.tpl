<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>RAWmakase</title>
  <desc>RAWmakase's logo in the theme's colors: the maki roll's nori in the main color around pale rice, and its salmon in orange with an aperture's blades drawn into it, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The logo's own drawing, on its 1024 unit square, without its tile. -->
    <g transform="translate(256 256) scale(.528) translate(-512 -512)">
      <!-- Its silhouette, as one hard shadow, as Hype's slides. -->
      <circle cx="512" cy="528" r="318" fill="{{ icon_shadow }}"/>
      <!-- The nori. -->
      <circle cx="512" cy="512" r="318" fill="url(#main)"/>
      <!-- The rice. -->
      <circle cx="512" cy="512" r="262" fill="{{ icon_paper }}"/>
      <!-- The salmon, with aperture blades pre-clipped to the salmon disc for QtSvg compatibility. -->
      <circle cx="512" cy="512" r="158" fill="{{ icon_orange }}"/>
      <path d="M492 454L650.3 454M552.2 465.7L631.4 602.8M572.2 523.7L493 660.8M532 570L373.7 570M471.8 558.3L392.6 421.2M451.8 500.3L531 363.2" fill="none" stroke="{{ icon_shadow }}" stroke-opacity=".4" stroke-width="16" stroke-linecap="round"/>
    </g>
  </g>
</svg>
