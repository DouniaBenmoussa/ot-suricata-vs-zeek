##! Policy OT P1-P7 (Passo 15) - script scritto da me.
##! Indirizzi = quelli del pacchetto Modbus (da verificare con ot_writes.log).

@load base/frameworks/notice
@load base/protocols/modbus

module OTPolicy;

export {
        redef enum Notice::Type += {
                P1_Master_Non_Autorizzato,
                P2_Function_Code_Non_Ammesso,
                P3_Scrittura_Coil_Manutenzione,
                P4_Scrittura_Stato_Processo,
                P5_Setpoint_Fuori_Range,
                P6_Lettura_Fuori_Mappa,
                P7_Frequenza_Scrittura
        };

        redef enum Log::ID += { LOG };

        type Scrittura: record {
                ts:        time   &log;
                uid:       string &log;
                orig_h:    addr   &log;
                func:      count  &log;
                tabella:   string &log;
                indirizzo: count  &log;
                valore:    count  &log;
        };
}

const plc = 10.10.10.130;
const hmi = 10.10.10.10;
const fc_ammessi: set[count] = { 1, 3, 6 };
const coil_manutenzione: set[count] = { 2, 3 };
const coil_stato: set[count] = { 0, 4 };
const reg_level = 0;
const reg_setpoint = 1;
const setpoint_min = 400;
const setpoint_max = 700;
const ultimo_coil = 4;
const ultimo_reg = 1;
const finestra_p7 = 10 sec;

global scritture_recenti: vector of time = vector();

event zeek_init()
        {
        Log::create_stream(OTPolicy::LOG, Log::Stream($columns=Scrittura, $path="ot_writes"));
        }

function avvisa(c: connection, n: Notice::Type, m: string)
        {
        NOTICE(Notice::Info($note=n, $msg=m, $conn=c));
        }

# P3, P4, P5: controlli su ogni singolo valore scritto
function registra(c: connection, fc: count, tabella: string, indirizzo: count, valore: count)
        {
        Log::write(OTPolicy::LOG, Scrittura($ts=network_time(), $uid=c$uid, $orig_h=c$id$orig_h,
                   $func=fc, $tabella=tabella, $indirizzo=indirizzo, $valore=valore));

        if ( tabella == "coil" && indirizzo in coil_manutenzione )
                avvisa(c, P3_Scrittura_Coil_Manutenzione,
                       fmt("scrittura del coil %d (manutenzione), valore %d, FC %d", indirizzo, valore, fc));

        if ( (tabella == "coil" && indirizzo in coil_stato) || (tabella == "holding" && indirizzo == reg_level) )
                avvisa(c, P4_Scrittura_Stato_Processo,
                       fmt("scrittura di %s %d (stato del processo), valore %d, FC %d", tabella, indirizzo, valore, fc));

        if ( tabella == "holding" && indirizzo == reg_setpoint && (valore < setpoint_min || valore > setpoint_max) )
                avvisa(c, P5_Setpoint_Fuori_Range,
                       fmt("setpoint %d fuori da %d-%d, FC %d", valore, setpoint_min, setpoint_max, fc));
        }

# P7: richieste di scrittura verso il PLC negli ultimi 10 secondi, da qualunque sorgente
function conta_scrittura(c: connection)
        {
        local adesso = network_time();
        local tenute: vector of time = vector();
        for ( i in scritture_recenti )
                if ( adesso - scritture_recenti[i] < finestra_p7 )
                        tenute[|tenute|] = scritture_recenti[i];
        tenute[|tenute|] = adesso;
        scritture_recenti = tenute;

        if ( |scritture_recenti| >= 2 )
                avvisa(c, P7_Frequenza_Scrittura,
                       fmt("%d richieste di scrittura verso il PLC negli ultimi %s", |scritture_recenti|, finestra_p7));
        }

# P1, P2: ogni richiesta Modbus verso il PLC
event modbus_message(c: connection, headers: ModbusHeaders, is_orig: bool)
        {
        if ( ! is_orig || c$id$resp_h != plc )
                return;

        if ( c$id$orig_h != hmi )
                avvisa(c, P1_Master_Non_Autorizzato,
                       fmt("richiesta Modbus FC %d da %s", headers$function_code, c$id$orig_h));

        if ( headers$function_code !in fc_ammessi )
                avvisa(c, P2_Function_Code_Non_Ammesso,
                       fmt("function code %d non ammesso", headers$function_code));
        }

# Scritture
event modbus_write_single_coil_request(c: connection, headers: ModbusHeaders, address: count, value: bool)
        {
        if ( c$id$resp_h != plc ) return;
        registra(c, 5, "coil", address, value ? 1 : 0);
        conta_scrittura(c);
        }

event modbus_write_single_register_request(c: connection, headers: ModbusHeaders, address: count, value: count)
        {
        if ( c$id$resp_h != plc ) return;
        registra(c, 6, "holding", address, value);
        conta_scrittura(c);
        }

event modbus_write_multiple_coils_request(c: connection, headers: ModbusHeaders, start_address: count, coils: ModbusCoils)
        {
        if ( c$id$resp_h != plc ) return;
        for ( i in coils )
                registra(c, 15, "coil", start_address + i, coils[i] ? 1 : 0);
        conta_scrittura(c);
        }

event modbus_write_multiple_registers_request(c: connection, headers: ModbusHeaders, start_address: count, registers: ModbusRegisters)
        {
        if ( c$id$resp_h != plc ) return;
        for ( i in registers )
                registra(c, 16, "holding", start_address + i, registers[i]);
        conta_scrittura(c);
        }

event modbus_read_write_multiple_registers_request(c: connection, headers: ModbusHeaders, read_start_address: count, read_quantity: count, write_start_address: count, write_registers: ModbusRegisters)
        {
        if ( c$id$resp_h != plc ) return;
        if ( read_start_address + read_quantity > ultimo_reg + 1 )
                avvisa(c, P6_Lettura_Fuori_Mappa,
                       fmt("lettura registri %d-%d fuori mappa (FC 23)", read_start_address, read_start_address + read_quantity - 1));
        for ( i in write_registers )
                registra(c, 23, "holding", write_start_address + i, write_registers[i]);
        conta_scrittura(c);
        }

# P6: letture fuori mappa
event modbus_read_coils_request(c: connection, headers: ModbusHeaders, start_address: count, quantity: count)
        {
        if ( c$id$resp_h != plc ) return;
        if ( start_address + quantity > ultimo_coil + 1 )
                avvisa(c, P6_Lettura_Fuori_Mappa,
                       fmt("lettura coil %d-%d fuori mappa", start_address, start_address + quantity - 1));
        }

event modbus_read_holding_registers_request(c: connection, headers: ModbusHeaders, start_address: count, quantity: count)
        {
        if ( c$id$resp_h != plc ) return;
        if ( start_address + quantity > ultimo_reg + 1 )
                avvisa(c, P6_Lettura_Fuori_Mappa,
                       fmt("lettura registri %d-%d fuori mappa", start_address, start_address + quantity - 1));
        }
