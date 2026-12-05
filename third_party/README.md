# third_party

Native libraries the platform's units load at run time (copied into bin by build-studio.ps1 and lumi, where
programs run from while they are developed). An application ships one only if a package it requires names it.

| file | used by | package | origin |
|---|---|---|---|
| win64\sc_http.dll | Net.Http.Api (HTTP client) | rtl | E:\SmartWorks\LIB\dll (SC's native libraries) |
| win64\sc_httpserver.dll | Net.HttpServer.Api (HTTP/SSE/WebSocket server, civetweb) | rtl | E:\SmartWorks\LIB\dll |
| win64\sc_mermaid.dll | Vcl.Mermaid (View > Model View: class diagram, unit graph; merman) | vclx | E:\SmartWorks\LIB\dll |
| win64\sc_thorvg.dll | Vcl.ThorVG (Lottie animations: TLottieViewer, TLottieButton) | vcllottie | E:\SmartWorks\LIB\dll |
