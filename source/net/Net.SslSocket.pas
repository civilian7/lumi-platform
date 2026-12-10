unit Net.SslSocket;

interface

uses
  Net.Socket.Base,
  Net.SslSocket.Base,
  Net.SslSocket.OpenSSL;

type
  // MbedTLS 백엔드는 제거됨 - OpenSSL 백엔드만 사용
  TSslConnection = TOpenSslConnection;

  TSslSocket = TOpenSslSocket;

implementation

end.
