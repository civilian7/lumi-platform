unit Winapi.IpTypes;

{ Delphi's Winapi.IpTypes for MoonCompiler (FPC): FPC's IpTypes passed on,
  with IP_ADAPTER_ADDRESSES in its Vista+ layout (_LH: link speeds, gateways,
  metrics, LUID ...) in place of FPC's XP one. }

interface

uses
  Windows, WinSock2, export IpTypes;

type
  PIP_ADAPTER_GATEWAY_ADDRESS_LH = ^IP_ADAPTER_GATEWAY_ADDRESS_LH;
  IP_ADAPTER_GATEWAY_ADDRESS_LH = record
    Union: record
      case Integer of
        0: (Alignment: ULONGLONG);
        1: (Length: ULONG; Reserved: DWORD);
    end;
    Next: PIP_ADAPTER_GATEWAY_ADDRESS_LH;
    Address: SOCKET_ADDRESS;
  end;
  PIP_ADAPTER_GATEWAY_ADDRESS = PIP_ADAPTER_GATEWAY_ADDRESS_LH;
  IP_ADAPTER_GATEWAY_ADDRESS = IP_ADAPTER_GATEWAY_ADDRESS_LH;
  PIP_ADAPTER_WINS_SERVER_ADDRESS_LH = ^IP_ADAPTER_WINS_SERVER_ADDRESS_LH;
  IP_ADAPTER_WINS_SERVER_ADDRESS_LH = IP_ADAPTER_GATEWAY_ADDRESS_LH;

  PIP_ADAPTER_DNS_SUFFIX = ^IP_ADAPTER_DNS_SUFFIX;
  IP_ADAPTER_DNS_SUFFIX = record
    Next: PIP_ADAPTER_DNS_SUFFIX;
    AString: array[0..255] of WideChar;
  end;

  { Vista+ unicast address (FPC's ends at LeaseLifetime) }
  PIP_ADAPTER_UNICAST_ADDRESS_LH = ^IP_ADAPTER_UNICAST_ADDRESS_LH;
  IP_ADAPTER_UNICAST_ADDRESS_LH = record
    Union: record
      case Integer of
        0: (Alignment: ULONGLONG);
        1: (Length: ULONG; Flags: DWORD);
    end;
    Next: PIP_ADAPTER_UNICAST_ADDRESS_LH;
    Address: SOCKET_ADDRESS;
    PrefixOrigin: IP_PREFIX_ORIGIN;
    SuffixOrigin: IP_SUFFIX_ORIGIN;
    DadState: IP_DAD_STATE;
    ValidLifetime: ULONG;
    PreferredLifetime: ULONG;
    LeaseLifetime: ULONG;
    OnLinkPrefixLength: UINT8;
  end;
  PIP_ADAPTER_UNICAST_ADDRESS = PIP_ADAPTER_UNICAST_ADDRESS_LH;
  IP_ADAPTER_UNICAST_ADDRESS = IP_ADAPTER_UNICAST_ADDRESS_LH;

  PIP_ADAPTER_ADDRESSES_LH = ^IP_ADAPTER_ADDRESSES_LH;
  IP_ADAPTER_ADDRESSES_LH = record
    Union: record
      case Integer of
        0: (Alignment: ULONGLONG);
        1: (Length: ULONG; IfIndex: DWORD);
    end;
    Next: PIP_ADAPTER_ADDRESSES_LH;
    AdapterName: PAnsiChar;
    FirstUnicastAddress: PIP_ADAPTER_UNICAST_ADDRESS;
    FirstAnycastAddress: PIP_ADAPTER_ANYCAST_ADDRESS;
    FirstMulticastAddress: PIP_ADAPTER_MULTICAST_ADDRESS;
    FirstDnsServerAddress: PIP_ADAPTER_DNS_SERVER_ADDRESS;
    DnsSuffix: PWideChar;
    Description: PWideChar;
    FriendlyName: PWideChar;
    PhysicalAddress: array[0..MAX_ADAPTER_ADDRESS_LENGTH - 1] of Byte;
    PhysicalAddressLength: ULONG;
    Flags: ULONG;
    Mtu: ULONG;
    IfType: ULONG;
    OperStatus: IF_OPER_STATUS;
    Ipv6IfIndex: ULONG;
    ZoneIndices: array[0..15] of ULONG;
    FirstPrefix: PIP_ADAPTER_PREFIX;
    TransmitLinkSpeed: UInt64;
    ReceiveLinkSpeed: UInt64;
    FirstWinsServerAddress: PIP_ADAPTER_WINS_SERVER_ADDRESS_LH;
    FirstGatewayAddress: PIP_ADAPTER_GATEWAY_ADDRESS_LH;
    Ipv4Metric: ULONG;
    Ipv6Metric: ULONG;
    Luid: UInt64;
    Dhcpv4Server: SOCKET_ADDRESS;
    CompartmentId: UINT32;
    NetworkGuid: TGUID;
    ConnectionType: UINT32;
    TunnelType: UINT32;
    Dhcpv6Server: SOCKET_ADDRESS;
    Dhcpv6ClientDuid: array[0..129] of Byte;
    Dhcpv6ClientDuidLength: ULONG;
    Dhcpv6Iaid: ULONG;
    FirstDnsSuffix: PIP_ADAPTER_DNS_SUFFIX;
  end;
  IP_ADAPTER_ADDRESSES = IP_ADAPTER_ADDRESSES_LH;
  PIP_ADAPTER_ADDRESSES = PIP_ADAPTER_ADDRESSES_LH;
  TIpAdapterAddresses = IP_ADAPTER_ADDRESSES;
  PIpAdapterAddresses = PIP_ADAPTER_ADDRESSES;

implementation

end.
