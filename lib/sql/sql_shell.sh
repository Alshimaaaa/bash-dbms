#!/bin/bash
# sql_shell.sh - reads statements, finds out which one it is, calls the right function


run_statement(){
    local s="$1"
    s="${s//$'\n'/ }"
    s="${s//$'\t'/ }"
    s="$(trim "$s")"
    [[ -z "$s" ]] && return 0

    local N="$NAME_RE"

    if   match "$s" "^CREATE[[:space:]]+DATABASE[[:space:]]+($N)\$"; then sql_create_db "${M[1]}"
    elif match "$s" "^DROP[[:space:]]+DATABASE[[:space:]]+($N)\$";   then sql_drop_db "${M[1]}"
    elif match "$s" "^SHOW[[:space:]]+DATABASES\$";                  then sql_show_dbs
    elif match "$s" "^USE[[:space:]]+($N)\$";                        then sql_use_db "${M[1]}"
    elif match "$s" "^SHOW[[:space:]]+TABLES\$";                     then sql_show_tables
    elif match "$s" "^(DESCRIBE|DESC)[[:space:]]+($N)\$";            then sql_describe "${M[2]}"
    elif match "$s" "^DROP[[:space:]]+TABLE[[:space:]]+($N)\$";      then sql_drop_table "${M[1]}"
    elif match "$s" "^CREATE[[:space:]]+TABLE[[:space:]]+($N)[[:space:]]*\\((.*)\\)\$"
    then
        sql_create_table "${M[1]}" "${M[2]}"
    elif match "$s" "^INSERT[[:space:]]+INTO[[:space:]]+($N)[[:space:]]*(\\(([^)]*)\\))?[[:space:]]*VALUES[[:space:]]*\\((.*)\\)\$"
    then
        sql_insert "${M[1]}" "${M[3]}" "${M[4]}"
    elif match "$s" "^SELECT[[:space:]]+([^'\"]+)[[:space:]]+FROM[[:space:]]+($N)([[:space:]]+.*)?\$"
    then
        local list="$(trim "${M[1]}")" tname="${M[2]}" tail="$(trim "${M[3]}")" where=""
        if [[ -n "$tail" ]]
        then
            if match "$tail" '^WHERE[[:space:]]+(.+)$'
            then
                where="$(trim "${M[1]}")"
            else
                err "Syntax error near: $tail"
                return 1
            fi
        fi
        sql_select "$list" "$tname" "$where"
    elif match "$s" "^UPDATE[[:space:]]+($N)[[:space:]]+SET[[:space:]]+(.+)\$"
    then
        local tname="${M[1]}" rest="${M[2]}"
        split_where "$rest"
        sql_update "$tname" "$SETPART" "$WHEREPART"
    elif match "$s" "^DELETE[[:space:]]+FROM[[:space:]]+($N)([[:space:]]+.*)?\$"
    then
        local tname="${M[1]}" tail="$(trim "${M[2]}")" where=""
        if [[ -n "$tail" ]]
        then
            if match "$tail" '^WHERE[[:space:]]+(.+)$'
            then
                where="$(trim "${M[1]}")"
            else
                err "Syntax error near: $tail"
                return 1
            fi
        fi
        sql_delete "$tname" "$where"
    else
        err "Syntax error. Type 'help' to see the supported statements."
        return 1
    fi
}

show_help(){
    cat <<'EOF'
Supported statements (end each one with ;)

  CREATE DATABASE name;            DROP DATABASE name;
  SHOW DATABASES;                  USE name;
  SHOW TABLES;                     DESCRIBE table;
  CREATE TABLE t (id int PRIMARY KEY, name string, age int);
  DROP TABLE t;
  INSERT INTO t VALUES (1, 'ali', 20);
  INSERT INTO t (id, name) VALUES (2, 'sara');
  SELECT * FROM t;
  SELECT name, age FROM t WHERE age >= 18;
  UPDATE t SET age = 21, name = 'ali' WHERE id = 1;
  DELETE FROM t WHERE id = 2;

Notes
  - Data types: int, string (strings go in 'single' or "double" quotes)
  - WHERE takes one condition:  column  =  !=  <  >  <=  >=  value
  - exit / quit leaves the shell
EOF
}

process_buffer(){      # runs every complete statement found in BUFFER
    local buf="$BUFFER" cur="" q="" ch i
    for ((i=0; i<${#buf}; i++))
    do
        ch="${buf:i:1}"
        if [[ -n "$q" ]]
        then
            cur+="$ch"
            [[ "$ch" == "$q" ]] && q=""
        elif [[ "$ch" == "'" || "$ch" == '"' ]]
        then
            q="$ch"
            cur+="$ch"
        elif [[ "$ch" == ";" ]]
        then
            run_statement "$cur"
            cur=""
        else
            cur+="$ch"
        fi
    done
    BUFFER="$cur"
}

sql_shell(){
    local line t prompt interactive=0
    [[ -t 0 ]] && interactive=1
    BUFFER=""

    if [[ $interactive -eq 1 ]]
    then
        echo "bash-dbms SQL shell  -  type 'help' for the statements, 'exit' to quit"
    fi

    while true
    do
        if [[ -z "$(trim "$BUFFER")" ]]
        then
            prompt="sql${CURRENT_DB_NAME:+($CURRENT_DB_NAME)}> "
        else
            prompt="    -> "
        fi

        if [[ $interactive -eq 1 ]]
        then
            IFS= read -r -e -p "$prompt" line || { echo; break; }
        else
            IFS= read -r line || [[ -n "$line" ]] || break
        fi

        if [[ -z "$(trim "$BUFFER")" ]]
        then
            t="$(trim "$line")"
            t="${t%;}"
            case "${t,,}" in
                exit|quit|"\\q") break ;;
                help|"\\h"|"?")  show_help; continue ;;
                ""|--*)          continue ;;
            esac
        fi

        BUFFER+="$line"$'\n'
        process_buffer
    done
}
