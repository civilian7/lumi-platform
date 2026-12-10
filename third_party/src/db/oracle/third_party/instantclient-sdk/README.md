# Oracle Instant Client SDK (빌드용 부분)

`lumioracle.dll` 이 컴파일·링크에 쓰는 OCI SDK. **git 에 넣는다** — 각 폴더의 `SDK_LICENSE` 가
수정하지 않은 재배포를 허용한다(라이선스 사본을 함께 둘 것). 실행에 필요한 `oci.dll` 은 넣지 않는다 —
`/DELAYLOAD` 라 쓰는 기계의 Instant Client(Basic)를 쓴다.

| 폴더 | 원본 | SHA256 (zip) |
|---|---|---|
| `x64/` | `instantclient-sdk-windows.x64-23.26.3.0.0.zip` | `c37f1a8b47258129d6ca40987fb2cedcd5109856492927526cb5395b07f30864` |
| `x86/` | `instantclient-sdk-nt-21.23.0.0.0dbru.zip` | `e922a37d331140741adf346db2f9df314796b956ca49288afa44ebd852f231dc` |

- 받은 곳: <https://www.oracle.com/database/technologies/instant-client/winx64-64-downloads.html>,
  <https://www.oracle.com/database/technologies/instant-client/microsoft-windows-32-downloads.html>.
  페이지에 체크섬이 없어 위 값은 받은 파일에서 쟀다(2026-10-14).
- 32비트는 21 이 마지막이다(23 은 x64 만 낸다).
- 담은 것: `sdk/include/` 전부, `sdk/lib/msvc/oci.lib`, `SDK_LICENSE`. 뺀 것: `sdk/lib/bc`(Borland)·데모·`ott`.

주의: 2026-10-14 전에는 CMake 가 `C:/oracle/instantclient_23_0`·`instantclient_21_22` 를 박아 두었고
DEPENDENCIES.md 에도 없어 새 PC 에서 `oci.h` 를 못 찾았다.
