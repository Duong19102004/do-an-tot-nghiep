#pragma once
#include <Arduino.h>

#define MAX_SCHEDULES      8
#define MAX_SCHED_ACTIONS  4

struct SchedAction {
    uint8_t slave_id;
    char    node_name[24];
    float   value;
};

struct ScheduleRule {
    uint8_t  id;
    char     name[32];
    bool     enable;
    uint8_t  days;          // bitmask: bit0=T2(Mon)..bit6=CN(Sun)
    uint8_t  on_hour;
    uint8_t  on_min;
    uint8_t  off_hour;
    uint8_t  off_min;
    bool     has_off;       // true = có giờ tắt, false = chỉ bật
    SchedAction actions[MAX_SCHED_ACTIONS];
    uint8_t  action_count;
    bool     on_fired;      // đã fire ON hôm nay chưa (tránh lặp)
    bool     off_fired;     // đã fire OFF hôm nay chưa
    uint8_t  last_fire_day; // ngày cuối cùng đã fire (1-31)
};

struct ScheduleConfig {
    ScheduleRule rules[MAX_SCHEDULES];
    uint8_t      rule_count;
};
