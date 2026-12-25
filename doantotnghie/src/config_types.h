#pragma once
#include <Arduino.h>

// ============================================================================
// GIỚI HẠN HỆ THỐNG
// ============================================================================
#define MAX_PORTS            1
#define MAX_SLAVES_PER_PORT  4
#define MAX_NODES_PER_SLAVE  15
#define MAX_BLOCKS_PER_SLAVE 8
#define MAX_NODES_PER_BLOCK  8

// ============================================================================
// KIỂU DỮ LIỆU NODE
// ============================================================================
enum NodeDataType : uint8_t {
    NTYPE_BIT        = 0,
    NTYPE_SIGNED     = 1,
    NTYPE_UNSIGNED   = 2,
    NTYPE_FLOAT_ABCD = 3,
    NTYPE_FLOAT_BADC = 4,
    NTYPE_FLOAT_CDAB = 5,
    NTYPE_FLOAT_DCBA = 6,
    NTYPE_LONG_ABCD  = 7,
    NTYPE_LONG_BADC  = 8,
    NTYPE_LONG_CDAB  = 9,
    NTYPE_LONG_DCBA  = 10,
    NTYPE_TEXT       = 11
};

struct NodeCfg {
    uint16_t     id;
    char         name[24];
    char         desc[32];
    uint8_t      fc;
    uint16_t     reg_addr;
    uint8_t      bit_pos;
    uint8_t      reg_size;
    NodeDataType type;
    uint8_t      deci;
    uint8_t      rw;
    char         form[32];
    char         in_form[32];
    float        deadband;
    float        last_pub_value;
    float        value;
    int32_t      value_int32;
    char         text[64];
    bool         is_long;
    bool         valid;
};

struct BlockCfg {
    uint8_t  fc;
    uint16_t start_addr;
    uint16_t reg_count;
    uint8_t  node_idx[MAX_NODES_PER_BLOCK];
    uint8_t  node_count;
};

struct SlaveCfg {
    uint8_t  id;
    char     name[32];
    char     desc[64];
    bool     enable;
    uint8_t  slave_id;          // Modbus slave ID (RTU: địa chỉ slave, TCP: unit ID)

    // RTU fields
    uint32_t baudrate;          // 9600, 19200, ...
    char     serial_config[8];  // "8N1", "8E1", "8O1"

    // TCP fields (giữ lại để không phá code cũ, để trống khi dùng RTU)
    char     ip[16];
    uint16_t tcp_port;

    uint16_t response_timeout;
    uint16_t delay_between_poll;
    uint8_t  max_block;
    uint16_t preco_time;
    NodeCfg  nodes[MAX_NODES_PER_SLAVE];
    uint8_t  node_count;
    BlockCfg blocks[MAX_BLOCKS_PER_SLAVE];
    uint8_t  block_count;
};

enum ProtocolType { PROTO_UNKNOWN, PROTO_MB_TCP, PROTO_MB_RTU };

struct PortCfg {
    uint8_t      id;
    char         name[32];
    bool         enable;
    ProtocolType protocol;

    // RTU: serial port (Serial2)
    // TCP: IP/port của bus (thường để trống, slave tự có IP riêng)
    char         ip[16];
    uint16_t     tcp_port;

    SlaveCfg     slaves[MAX_SLAVES_PER_PORT];
    uint8_t      slave_count;
};

struct AppConfig {
    PortCfg ports[MAX_PORTS];
    uint8_t port_count;
};
