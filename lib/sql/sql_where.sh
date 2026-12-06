#!/bin/bash
# sql_where.sh - reads and validates the WHERE condition
# AWK in SELECT, UPDATE, and DELETE checks the actual table rows.

RE_COND="^($NAME_RE)[[:space:]]*(<=|>=|<>|!=|=|<|>)[[:space:]]*(.+)\$"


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

