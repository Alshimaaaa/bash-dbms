#!/bin/bash
# sql_common.sh - small helpers shared by every SQL file

NAME_RE='[A-Za-z_][A-Za-z0-9_]*'

err(){ echo "ERROR: $*"; return 1; }

trim(){
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

match(){
    shopt -s nocasematch
    [[ $1 =~ $2 ]]
    local r=$?
    M=("${BASH_REMATCH[@]}")
    shopt -u nocasematch
    return $r
}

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
