#pragma once
#include <Arduino.h>
#include <WiFi.h>
#include "config_types.h"

#ifndef WRITE_SINGLE_COIL
#define WRITE_SINGLE_COIL    0x05
#define WRITE_MULTIPLE_COILS 0x0F
#endif
#define WRITE_HOLD_REGISTER  0x06
#define WRITE_MULT_REGISTERS 0x10

// Serial2 pins cho RTU — TX=GPIO27, RX=GPIO26
#define RTU_RX_PIN   26
#define RTU_TX_PIN   27
#define RTU_TIMEOUT_MS 5000

struct WriteCmd {
    uint8_t port_idx;
    uint8_t slave_idx;
    uint8_t node_idx;
    float   value;
    bool    sync_to_linkage;
};

extern AppConfig*        g_appCfg;
extern SemaphoreHandle_t g_cfg_mutex;
extern bool              g_slave_connected[MAX_PORTS][MAX_SLAVES_PER_PORT];
extern volatile bool     g_slave_sync_pending[MAX_PORTS][MAX_SLAVES_PER_PORT];
extern volatile bool     g_slave_sync_due[MAX_PORTS][MAX_SLAVES_PER_PORT];
extern volatile bool     g_reload_flag;
extern QueueHandle_t     modbusWriteQueue;
extern QueueHandle_t     mqttFeedbackQueue;

int  init_modbus(AppConfig* cfg);
void prepare_data_write_modbus(byte* payload, unsigned int length);
uint32_t get_slave_error_count(uint8_t port_idx, uint8_t slave_idx);
uint32_t get_slave_read_count(uint8_t port_idx, uint8_t slave_idx);
