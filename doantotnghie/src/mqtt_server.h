#pragma once
#include <Arduino.h>
#include <freertos/FreeRTOS.h>
#include <freertos/queue.h>

void init_mqtt_server();
bool is_mqtt_connected();
void set_mqtt_enabled(bool enabled);

struct AlertMsg {
    char topic[64];
    char payload[256];
};

extern QueueHandle_t mqttAlertQueue;

extern volatile bool g_mqtt_trigger_publish;
extern volatile bool g_mqtt_trigger_sched_publish;
extern volatile bool g_mqtt_trigger_config_publish;

void prepare_data_write_modbus(byte* payload, unsigned int length);

