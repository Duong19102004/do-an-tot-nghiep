#pragma once
#include <Arduino.h>

#define MAX_LINKAGE_RULES   20
#define MAX_LINKAGE_ACTIONS 4

struct LinkageWriteAction {
    uint8_t slave_id;
    char    node_name[24];
    float   value;
    bool    enable;
};

struct LinkageRule {
    uint8_t  id;
    char     name[32];
    bool     enable;
    char     cond_node[24];
    char     cond_op[4];
    float    cond_value;
    bool     periodic_enable;
    uint32_t interval_ms;
    uint32_t last_trigger;
    bool     last_condition;
    LinkageWriteAction actions[MAX_LINKAGE_ACTIONS];
    uint8_t  action_count;
    bool     alert_enable;
    char     alert_topic[64];
    char     alert_payload[128];
};

struct LinkageConfig {
    uint32_t    report_interval;
    LinkageRule rules[MAX_LINKAGE_RULES];
    uint8_t     rule_count;
};
