PROGRAM tank
  VAR
    level AT %QW0 : INT;
    setpoint AT %QW1 : INT;
    pump AT %QX0.0 : BOOL;
    maint_mode AT %QX0.2 : BOOL;
    manual_pump AT %QX0.3 : BOOL;
    overflow AT %QX0.4 : BOOL;
  END_VAR
  VAR
    initialized : BOOL := FALSE;
  END_VAR

  (* valori iniziali, una sola volta alla partenza *)
  IF NOT initialized THEN
    level := 300;
    setpoint := 500;
    initialized := TRUE;
  END_IF;

  (* logica di controllo della pompa *)
  IF maint_mode THEN
    pump := manual_pump;
  ELSIF level < setpoint - 20 THEN
    pump := TRUE;
  ELSIF level > setpoint THEN
    pump := FALSE;
  END_IF;

  (* la pompa riempie, lo scarico svuota *)
  IF pump THEN
    level := level + 3;
  END_IF;
  IF level > 0 THEN
    level := level - 1;
  END_IF;
  IF level > 1200 THEN
    level := 1200;
  END_IF;
  IF level >= 1000 THEN
    overflow := TRUE;
  END_IF;
END_PROGRAM

CONFIGURATION Config0
  RESOURCE Res0 ON PLC
    TASK task0(INTERVAL := T#100ms, PRIORITY := 0);
    PROGRAM instance0 WITH task0 : tank;
  END_RESOURCE
END_CONFIGURATION
