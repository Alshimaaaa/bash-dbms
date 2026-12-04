#!/bin/bash
# =============================================================
#  sql.sh  -  Bonus: use SQL code or the GUI instead of the menu
#
#  ./sql.sh               choose a mode (SQL / GUI / classic menu)
#  ./sql.sh --sql         open the SQL shell directly
#  ./sql.sh --gui         open the zenity GUI directly
#  ./sql.sh --menu        open the classic menu
#  ./sql.sh -f file.sql   run the SQL statements in a file
#
#  It uses the same storage as the menu and the GUI
#  (<table>.meta and <table>.data inside a database folder),
#  so everything created in one mode shows up in the others.
# =============================================================

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$DIR/lib/common.sh"      # gives us $DB and is_valid_name

CURRENT_DB=""
CURRENT_DB_NAME=""

NAME_RE='[A-Za-z_][A-Za-z0-9_]*'
RE_COND="^($NAME_RE)[[:space:]]*(<=|>=|<>|!=|=|<|>)[[:space:]]*(.+)\$"

# ---------------------------------------------------------------
#  small helpers
# ---------------------------------------------------------------
err(){ echo "ERROR: $*"; return 1; }

trim(){
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

# match "text" "regex"  -> case-insensitive, result in array M
match(){
    shopt -s nocasematch
    [[ $1 =~ $2 ]]
    local r=$?
    M=("${BASH_REMATCH[@]}")
    shopt -u nocasematch
    return $r
}

# split_csv "a, 'b, c', d" -> CSV_ITEMS (quote aware, quotes kept)
split_csv(){
    CSV_ITEMS=()
    local s="$1" cur="" q="" ch i
    for ((i=0; i<${#s}; i++))
    do
        ch="${s:i:1}"
        if [[ -n "$q" ]]
        then
            cur+="$ch"
            [[ "$ch" == "$q" ]] && q=""
        elif [[ "$ch" == "'" || "$ch" == '"' ]]
        then
            q="$ch"
            cur+="$ch"
        elif [[ "$ch" == "," ]]
        then
            CSV_ITEMS+=("$(trim "$cur")")
            cur=""
        else
            cur+="$ch"
        fi
    done
    if [[ -n "$q" ]]
    then
        err "Unclosed quote"
        return 1
    fi
    CSV_ITEMS+=("$(trim "$cur")")
    return 0
}

# split_where "x = 1 WHERE id = 2" -> SETPART, WHEREPART (quote aware)
split_where(){
    local s="$1" q="" ch i
    SETPART="$s"
    WHEREPART=""
    for ((i=0; i<${#s}; i++))
    do
        ch="${s:i:1}"
        if [[ -n "$q" ]]
        then
            [[ "$ch" == "$q" ]] && q=""
        elif [[ "$ch" == "'" || "$ch" == '"' ]]
        then
            q="$ch"
        elif [[ "$ch" =~ [[:space:]] ]] && match "${s:i}" '^[[:space:]]+WHERE[[:space:]]+(.*)$'
        then
            SETPART="${s:0:i}"
            WHEREPART="$(trim "${M[1]}")"
            return
        fi
    done
}

norm_int(){        # "007" -> 7 , "-0" -> 0   (result in NORM)
    local n="$1" sign=""
    if [[ "$n" == -* ]]
    then
        sign="-"
        n="${n#-}"
    fi
    n=$((10#$n))
    [[ "$n" == "0" ]] && sign=""
    NORM="$sign$n"
}

# parse_value "'text'" -> VAL="text" QUOTED=1 ; "NULL" -> VAL=NULL
parse_value(){
    local v="$1" first last
    QUOTED=0
    first="${v:0:1}"
    last="${v: -1}"
    if [[ ${#v} -ge 2 && ( "$first" == "'" || "$first" == '"' ) && "$last" == "$first" ]]
    then
        VAL="${v:1:${#v}-2}"
        QUOTED=1
    elif [[ "${v^^}" == "NULL" ]]
    then
        VAL="NULL"
    else
        VAL="$v"
    fi
}

# check_value <column index>  : checks VAL against the column datatype / PK
check_value(){
    local i="$1" name="${COLS[$1]}" type="${TYPES[$1]}"

    if [[ -z "$VAL" || "$VAL" == "NULL" ]]
    then
        VAL="NULL"
        if [[ "${PKS[$i]}" == "PK" ]]
        then
            err "Primary key '$name' can't be NULL"
            return 1
        fi
        return 0
    fi

    if [[ "$type" == "int" ]]
    then
        if [[ ! "$VAL" =~ ^-?[0-9]+$ ]]
        then
            err "Column '$name' expects an int, got '$VAL'"
            return 1
        fi
        if [[ ${#VAL} -gt 18 ]]
        then
            err "Integer too large for column '$name'"
            return 1
        fi
        norm_int "$VAL"
        VAL="$NORM"
    else
        if [[ $QUOTED -eq 0 ]]
        then
            err "String value for '$name' must be quoted, e.g. 'text'"
            return 1
        fi
        if [[ "$VAL" == *:* ]]
        then
            err "Strings can't contain ':' (column '$name')"
            return 1
        fi
    fi
    return 0
}

# ---------------------------------------------------------------
#  table loading
# ---------------------------------------------------------------
load_table(){
    local name="$1" c t p
    if [[ -z "$CURRENT_DB" ]]
    then
        err "No database selected. Use: USE <db_name>;"
        return 1
    fi
    if [[ ! -f "$CURRENT_DB/$name.meta" ]]
    then
        err "Table '$name' doesn't exist"
        return 1
    fi

    COLS=(); TYPES=(); PKS=(); PKI=-1
    while IFS=: read -r c t p || [[ -n "$c" ]]
    do
        [[ -z "$c" ]] && continue
        [[ "$p" == "PK" ]] && PKI=${#COLS[@]}
        COLS+=("$c")
        TYPES+=("$t")
        PKS+=("$p")
    done < "$CURRENT_DB/$name.meta"

    NCOL=${#COLS[@]}
    TAB_DATA="$CURRENT_DB/$name.data"
    [[ -f "$TAB_DATA" ]] || : > "$TAB_DATA"
    return 0
}

load_rows(){
    ROWS=()
    local line
    while IFS= read -r line || [[ -n "$line" ]]
    do
        [[ -n "$line" ]] && ROWS+=("$line")
    done < "$TAB_DATA"
}

write_rows(){          # writes the array NEWROWS back to the data file
    if [[ ${#NEWROWS[@]} -eq 0 ]]
    then
        : > "$TAB_DATA"
    else
        printf '%s\n' "${NEWROWS[@]}" > "$TAB_DATA"
    fi
}

col_idx(){             # col_idx name -> IDX (case-insensitive)
    local i
    IDX=-1
    for i in "${!COLS[@]}"
    do
        if [[ "${COLS[$i],,}" == "${1,,}" ]]
        then
            IDX=$i
            return 0
        fi
    done
    return 1
}

split_row(){           # split_row "1:ali:20" -> F[]
    F=()
    IFS=: read -r -a F <<< "$1"
    while [[ ${#F[@]} -lt $NCOL ]]
    do
        F+=("NULL")
    done
}

join_row(){
    local IFS=:
    printf '%s' "${F[*]}"
}

# ---------------------------------------------------------------
#  WHERE
# ---------------------------------------------------------------
parse_where(){         # parse_where "id = 3"  (empty = no condition)
    W_IDX=-1
    [[ -z "$1" ]] && return 0

    if ! match "$1" "$RE_COND"
    then
        err "Invalid WHERE condition. Use: column <op> value  (=, !=, <, >, <=, >=)"
        return 1
    fi
    if ! col_idx "${M[1]}"
    then
        err "Unknown column '${M[1]}' in WHERE"
        return 1
    fi

    W_IDX=$IDX
    W_OP="${M[2]}"
    [[ "$W_OP" == "<>" ]] && W_OP="!="
    W_TYPE="${TYPES[$W_IDX]}"

    parse_value "$(trim "${M[3]}")"
    W_VAL="$VAL"

    if [[ "$W_TYPE" == "int" ]]
    then
        if [[ ! "$W_VAL" =~ ^-?[0-9]+$ ]]
        then
            err "Column '${COLS[$W_IDX]}' is int, so compare it with a number"
            return 1
        fi
        norm_int "$W_VAL"
        W_VAL="$NORM"
    elif [[ $QUOTED -eq 0 ]]
    then
        err "Strings must be quoted in WHERE, e.g. name = 'ali'"
        return 1
    fi
    return 0
}

row_matches(){         # uses F[] , returns 0 when the row passes the WHERE
    [[ $W_IDX -lt 0 ]] && return 0
    local v="${F[$W_IDX]}"
    [[ "$v" == "NULL" ]] && return 1

    if [[ "$W_TYPE" == "int" ]]
    then
        [[ "$v" =~ ^-?[0-9]+$ ]] || return 1
        norm_int "$v"
        local a="$NORM"
        case "$W_OP" in
            "=")  [[ $a -eq $W_VAL ]] ;;
            "!=") [[ $a -ne $W_VAL ]] ;;
            "<")  [[ $a -lt $W_VAL ]] ;;
            ">")  [[ $a -gt $W_VAL ]] ;;
            "<=") [[ $a -le $W_VAL ]] ;;
            ">=") [[ $a -ge $W_VAL ]] ;;
        esac
    else
        case "$W_OP" in
            "=")  [[ "$v" == "$W_VAL" ]] ;;
            "!=") [[ "$v" != "$W_VAL" ]] ;;
            "<")  [[ "$v" < "$W_VAL" ]] ;;
            ">")  [[ "$v" > "$W_VAL" ]] ;;
            "<=") [[ "$v" < "$W_VAL" || "$v" == "$W_VAL" ]] ;;
            ">=") [[ "$v" > "$W_VAL" || "$v" == "$W_VAL" ]] ;;
        esac
    fi
}

# ---------------------------------------------------------------
#  database statements
# ---------------------------------------------------------------
sql_create_db(){
    local name="$1"
    if ! is_valid_name "$name"
    then
        err "Invalid database name"
    elif [[ -d "$DB/$name" ]]
    then
        err "Database '$name' already exists"
    else
        mkdir "$DB/$name"
        echo "Query OK, database '$name' created"
    fi
}

sql_drop_db(){
    local name="$1"
    if [[ ! -d "$DB/$name" ]]
    then
        err "Database '$name' doesn't exist"
        return 1
    fi
    rm -r -- "$DB/$name"
    if [[ "$CURRENT_DB" == "$DB/$name" ]]
    then
        CURRENT_DB=""
        CURRENT_DB_NAME=""
    fi
    echo "Query OK, database '$name' dropped"
}

sql_use_db(){
    local name="$1"
    if [[ ! -d "$DB/$name" ]]
    then
        err "Database '$name' doesn't exist"
        return 1
    fi
    CURRENT_DB="$DB/$name"
    CURRENT_DB_NAME="$name"
    echo "Database changed to '$name'"
}

sql_show_dbs(){
    if [[ -z "$(ls -A "$DB")" ]]
    then
        echo "No databases exist"
    else
        HEAD=("Databases")
        CELLS=()
        local d
        for d in "$DB"/*/
        do
            d="${d%/}"
            CELLS+=("${d##*/}")
        done
        print_table
    fi
}

# ---------------------------------------------------------------
#  table statements
# ---------------------------------------------------------------
sql_show_tables(){
    if [[ -z "$CURRENT_DB" ]]
    then
        err "No database selected. Use: USE <db_name>;"
        return 1
    fi
    HEAD=("Tables_in_$CURRENT_DB_NAME")
    CELLS=()
    local f
    for f in "$CURRENT_DB"/*.meta
    do
        [[ -e "$f" ]] || continue
        f="${f##*/}"
        CELLS+=("${f%.meta}")
    done
    if [[ ${#CELLS[@]} -eq 0 ]]
    then
        echo "No tables exist"
    else
        print_table
    fi
}

sql_describe(){
    load_table "$1" || return 1
    HEAD=("Column" "Type" "Key")
    CELLS=()
    local i
    for ((i=0; i<NCOL; i++))
    do
        CELLS+=("${COLS[i]}" "${TYPES[i]}" "${PKS[i]}")
    done
    print_table
}

sql_create_table(){
    local name="$1" defs="$2"
    local cname ctype rest def pk_col="" i

    if [[ -z "$CURRENT_DB" ]]
    then
        err "No database selected. Use: USE <db_name>;"
        return 1
    fi
    if ! is_valid_name "$name"
    then
        err "Invalid table name"
        return 1
    fi
    if [[ -f "$CURRENT_DB/$name.meta" ]]
    then
        err "Table '$name' already exists"
        return 1
    fi

    split_csv "$defs" || return 1

    local -a c_names=() c_types=() c_pk=()
    for def in "${CSV_ITEMS[@]}"
    do
        if [[ -z "$def" ]]
        then
            err "Empty column definition"
            return 1
        fi

        # table level:  PRIMARY KEY (col)
        if match "$def" "^PRIMARY[[:space:]]+KEY[[:space:]]*\\(($NAME_RE)\\)\$"
        then
            if [[ -n "$pk_col" ]]
            then
                err "Only one primary key is allowed"
                return 1
            fi
            pk_col="${M[1]}"
            continue
        fi

        # column level:  name type [PRIMARY KEY]
        if ! match "$def" "^($NAME_RE)[[:space:]]+([A-Za-z]+)(\\([0-9 ]*\\))?([[:space:]]+(.*))?\$"
        then
            err "Invalid column definition: $def"
            return 1
        fi
        cname="${M[1]}"
        ctype="${M[2],,}"
        rest="$(trim "${M[5]}")"

        case "$ctype" in
            int|integer)               ctype="int" ;;
            string|text|varchar|char)  ctype="string" ;;
            *)
                err "Unsupported data type '$ctype' (use int or string)"
                return 1
                ;;
        esac

        for i in "${!c_names[@]}"
        do
            if [[ "${c_names[$i],,}" == "${cname,,}" ]]
            then
                err "Column '$cname' is used twice"
                return 1
            fi
        done

        local is_pk=""
        if [[ -n "$rest" ]]
        then
            if match "$rest" '^PRIMARY[[:space:]]+KEY$'
            then
                is_pk="PK"
                if [[ -n "$pk_col" ]]
                then
                    err "Only one primary key is allowed"
                    return 1
                fi
                pk_col="$cname"
            else
                err "Unsupported option '$rest' (only PRIMARY KEY is supported)"
                return 1
            fi
        fi

        c_names+=("$cname")
        c_types+=("$ctype")
        c_pk+=("$is_pk")
    done

    if [[ ${#c_names[@]} -eq 0 ]]
    then
        err "A table needs at least one column"
        return 1
    fi

    # resolve  PRIMARY KEY (col)  written as a separate item
    local meta="" found=0
    for i in "${!c_names[@]}"
    do
        if [[ "${c_names[$i],,}" == "${pk_col,,}" && -n "$pk_col" ]]
        then
            c_pk[$i]="PK"
            found=1
        fi
        meta+="${c_names[$i]}:${c_types[$i]}:${c_pk[$i]}"$'\n'
    done
    if [[ -n "$pk_col" && $found -eq 0 ]]
    then
        err "Primary key column '$pk_col' is not defined"
        return 1
    fi

    printf '%s' "$meta" > "$CURRENT_DB/$name.meta"
    : > "$CURRENT_DB/$name.data"
    echo "Query OK, table '$name' created"
}

sql_drop_table(){
    local name="$1"
    if [[ -z "$CURRENT_DB" ]]
    then
        err "No database selected. Use: USE <db_name>;"
        return 1
    fi
    if [[ ! -f "$CURRENT_DB/$name.meta" ]]
    then
        err "Table '$name' doesn't exist"
        return 1
    fi
    rm -f "$CURRENT_DB/$name.meta" "$CURRENT_DB/$name.data"
    echo "Query OK, table '$name' dropped"
}

sql_insert(){
    local name="$1" collist="$2" vallist="$3"
    local -a vals=() map=()
    local i k item

    load_table "$name" || return 1

    split_csv "$vallist" || return 1
    vals=("${CSV_ITEMS[@]}")

    if [[ -n "$collist" ]]
    then
        split_csv "$collist" || return 1
        if [[ ${#CSV_ITEMS[@]} -ne ${#vals[@]} ]]
        then
            err "Column count (${#CSV_ITEMS[@]}) doesn't match value count (${#vals[@]})"
            return 1
        fi
        for item in "${CSV_ITEMS[@]}"
        do
            if ! col_idx "$item"
            then
                err "Unknown column '$item'"
                return 1
            fi
            for k in "${map[@]}"
            do
                if [[ "$k" == "$IDX" ]]
                then
                    err "Column '$item' is listed twice"
                    return 1
                fi
            done
            map+=("$IDX")
        done
    else
        if [[ ${#vals[@]} -ne $NCOL ]]
        then
            err "Table '$name' has $NCOL columns but ${#vals[@]} values were given"
            return 1
        fi
        for ((i=0; i<NCOL; i++))
        do
            map+=("$i")
        done
    fi

    F=()
    for ((i=0; i<NCOL; i++))
    do
        F+=("NULL")
    done

    for k in "${!map[@]}"
    do
        parse_value "${vals[$k]}"
        check_value "${map[$k]}" || return 1
        F[${map[$k]}]="$VAL"
    done

    if [[ $PKI -ge 0 ]]
    then
        if [[ "${F[$PKI]}" == "NULL" ]]
        then
            err "Primary key '${COLS[$PKI]}' can't be NULL"
            return 1
        fi
        local -a new_row=("${F[@]}")
        load_rows
        local row
        for row in "${ROWS[@]}"
        do
            split_row "$row"
            if [[ "${F[$PKI]}" == "${new_row[$PKI]}" ]]
            then
                err "Duplicate primary key '${new_row[$PKI]}' in column '${COLS[$PKI]}'"
                return 1
            fi
        done
        F=("${new_row[@]}")
    fi

    join_row >> "$TAB_DATA"
    echo >> "$TAB_DATA"
    echo "Query OK, 1 row inserted"
}

sql_select(){
    local list="$1" name="$2" where="$3"
    local -a sel=()
    local item row i

    load_table "$name" || return 1

    if [[ "$list" == "*" ]]
    then
        for ((i=0; i<NCOL; i++))
        do
            sel+=("$i")
        done
    else
        split_csv "$list" || return 1
        for item in "${CSV_ITEMS[@]}"
        do
            if ! col_idx "$item"
            then
                err "Unknown column '$item'"
                return 1
            fi
            sel+=("$IDX")
        done
    fi

    parse_where "$where" || return 1
    load_rows

    HEAD=()
    for i in "${sel[@]}"
    do
        HEAD+=("${COLS[$i]}")
    done

    CELLS=()
    local count=0
    for row in "${ROWS[@]}"
    do
        split_row "$row"
        if row_matches
        then
            count=$((count+1))
            for i in "${sel[@]}"
            do
                CELLS+=("${F[$i]}")
            done
        fi
    done

    if [[ $count -eq 0 ]]
    then
        echo "No matching records found."
    else
        print_table
        echo "$count row(s)"
    fi
}

sql_update(){
    local name="$1" setstr="$2" where="$3"
    local -a set_idx=() set_val=()
    local item row i k count=0

    load_table "$name" || return 1

    split_csv "$setstr" || return 1
    for item in "${CSV_ITEMS[@]}"
    do
        if ! match "$item" "^($NAME_RE)[[:space:]]*=[[:space:]]*(.+)\$"
        then
            err "Invalid assignment: $item  (use column = value)"
            return 1
        fi
        if ! col_idx "${M[1]}"
        then
            err "Unknown column '${M[1]}'"
            return 1
        fi
        local ci=$IDX
        parse_value "$(trim "${M[2]}")"
        check_value "$ci" || return 1
        set_idx+=("$ci")
        set_val+=("$VAL")
    done

    parse_where "$where" || return 1
    load_rows

    NEWROWS=()
    for row in "${ROWS[@]}"
    do
        split_row "$row"
        if row_matches
        then
            count=$((count+1))
            for k in "${!set_idx[@]}"
            do
                F[${set_idx[$k]}]="${set_val[$k]}"
            done
        fi
        NEWROWS+=("$(join_row)")
    done

    # the primary key must still be unique after the update
    if [[ $PKI -ge 0 ]]
    then
        local touches=0
        for k in "${set_idx[@]}"
        do
            [[ "$k" == "$PKI" ]] && touches=1
        done
        if [[ $touches -eq 1 && $count -gt 0 ]]
        then
            local -A seen=()
            for row in "${NEWROWS[@]}"
            do
                split_row "$row"
                if [[ -n "${seen[${F[$PKI]}]+x}" ]]
                then
                    err "Duplicate primary key '${F[$PKI]}' - nothing was changed"
                    return 1
                fi
                seen[${F[$PKI]}]=1
            done
        fi
    fi

    write_rows
    echo "Query OK, $count row(s) updated"
}

sql_delete(){
    local name="$1" where="$2"
    local row count=0

    load_table "$name" || return 1
    parse_where "$where" || return 1
    load_rows

    NEWROWS=()
    for row in "${ROWS[@]}"
    do
        split_row "$row"
        if row_matches
        then
            count=$((count+1))
        else
            NEWROWS+=("$row")
        fi
    done

    write_rows
    echo "Query OK, $count row(s) deleted"
}

# ---------------------------------------------------------------
#  pretty table output
# ---------------------------------------------------------------
print_table(){         # uses HEAD[] and CELLS[] (flat, row by row)
    local n=${#HEAD[@]} total=${#CELLS[@]} c i d cell line sep
    local -a W=()

    for ((c=0; c<n; c++))
    do
        W[c]=${#HEAD[c]}
    done
    for ((i=0; i<total; i++))
    do
        c=$((i % n))
        (( ${#CELLS[i]} > W[c] )) && W[c]=${#CELLS[i]}
    done

    sep="+"
    for ((c=0; c<n; c++))
    do
        printf -v d '%*s' $((W[c]+2)) ''
        sep+="${d// /-}+"
    done

    echo "$sep"
    line="|"
    for ((c=0; c<n; c++))
    do
        printf -v cell ' %-*s |' "${W[c]}" "${HEAD[c]}"
        line+="$cell"
    done
    echo "$line"
    echo "$sep"

    for ((i=0; i<total; i+=n))
    do
        line="|"
        for ((c=0; c<n; c++))
        do
            printf -v cell ' %-*s |' "${W[c]}" "${CELLS[i+c]}"
            line+="$cell"
        done
        echo "$line"
    done
    [[ $total -gt 0 ]] && echo "$sep"
}

# ---------------------------------------------------------------
#  statement dispatcher
# ---------------------------------------------------------------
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

# ---------------------------------------------------------------
#  SQL shell (interactive or from a file/pipe)
# ---------------------------------------------------------------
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

# ---------------------------------------------------------------
#  GUI / classic menu / mode chooser
# ---------------------------------------------------------------
launch_gui(){
    if ! command -v zenity > /dev/null 2>&1
    then
        echo "zenity is not installed (Fedora: sudo dnf install zenity)"
        return 1
    fi
    if [[ -z "$DISPLAY" && -z "$WAYLAND_DISPLAY" ]]
    then
        echo "No graphical display found. Run this from a desktop session."
        return 1
    fi
    bash "$DIR/dbms_gui.sh" 2> /dev/null
}

launch_menu(){
    (cd "$DIR" && bash ./dbms.sh)
}

usage(){
    cat <<'EOF'
Usage: ./sql.sh [option]

  (no option)    choose between the SQL shell, the GUI and the classic menu
  --sql, -s      open the SQL shell
  --gui, -g      open the GUI
  --menu, -m     open the classic menu
  -f FILE        run the SQL statements inside FILE
  --help, -h     show this message
EOF
}

chooser(){
    local choice
    while true
    do
        echo ""
        echo "=== bash-dbms ==="
        echo "1) Type SQL commands"
        echo "2) Use the GUI"
        echo "3) Use the classic menu"
        echo "4) Exit"
        read -r -p "Choose a mode: " choice
        case "$choice" in
            1) sql_shell ;;
            2) launch_gui ;;
            3) launch_menu ;;
            4) exit 0 ;;
            *) echo "Invalid option" ;;
        esac
    done
}

case "$1" in
    "")          chooser ;;
    --sql|-s)    sql_shell ;;
    --gui|-g)    launch_gui ;;
    --menu|-m)   launch_menu ;;
    -f|--file)
        if [[ ! -f "$2" ]]
        then
            echo "File not found: $2"
            exit 1
        fi
        sql_shell < "$2"
        ;;
    --help|-h)   usage ;;
    *)           usage; exit 1 ;;
esac
