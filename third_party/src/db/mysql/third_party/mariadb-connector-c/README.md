# MariaDB Connector/C 3.4.11 (선빌드)

`lumimysql.dll` 이 링크하고 옆에 함께 배포하는 클라이언트 라이브러리. **git 에 넣는다** —
PC 를 옮길 때마다 MSI 를 다시 받아 풀던 일을 없앤다(2026-10-14).

| 폴더 | 원본 | SHA256 (MSI) |
|---|---|---|
| `x64/` | `mariadb-connector-c-3.4.11-win64.msi` | `27f51f08b29936098db6010aed1dcc6a45b221c82bfff986fa1e3e5073a8e190` |
| `x86/` | `mariadb-connector-c-3.4.11-win32.msi` | `395850ee29efe1f1900aa4a100e06fbd9975d595126da2f74a0459c2f62f8c96` |

- 받은 곳: <https://dlm.mariadb.com/browse/c_connector/3.4.11/> (`windows-amd64`, `windows-x86`).
  MSI 는 「MariaDB USA, Inc.」 서명이 유효했다. 사이트에 체크섬은 공개돼 있지 않아 위 값은 받은 파일에서 쟀다.
- 라이선스: LGPL-2.1 (MariaDB Connector/C). 소스는 같은 페이지의 `mariadb-connector-c-3.4.11-src.zip`.
- 32비트도 같은 Connector 를 쓴다. 2026-10-14 전에는 vcpkg `libmariadb:x86-windows` 를 썼다 —
  비트수마다 출처·버전이 달랐고 openssl DLL 3개가 딸려 왔다(Connector 는 Schannel 이라 필요 없다).

## 담은 것

`include/` 전부, `lib/libmariadb.dll`·`lib/libmariadb.lib`, 그리고 `lib/plugin/` 의 인증 플러그인 넷:
`caching_sha2_password`·`sha256_password`·`client_ed25519`·`parsec`.

뺀 것: `.pdb`(각 수 MB), 쓰지 않는 정적 라이브러리 `mariadbclient.lib`,
`mysql_clear_password`(평문 비밀번호 — 일부러 뺀다)·`dialog`·`auth_gssapi_client`·`pvio_shmem`.

## 다시 만드는 법

```powershell
msiexec /a mariadb-connector-c-3.4.11-win64.msi /qn TARGETDIR=<임시폴더>
# <임시폴더>\MariaDB\MariaDB Connector C 64-bit\ 에서 위 「담은 것」만 x64\ 로 복사 (win32 는 x86\)
```
