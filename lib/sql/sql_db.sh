#!/bin/bash
# sql_db.sh - database statements (CREATE / DROP / USE / SHOW DATABASES)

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
    local dirs=("$DB"/*/)

    if [[ ! -d "${dirs[0]}" ]]
    then
        echo "No databases exist"
        return 0
    fi

    # AWK prints the database directory names
    printf '%s\n' "${dirs[@]}" | awk -F/ '
        BEGIN{
            printf "%-25s\n", "Databases"
            print "-------------------------"
        }
        {
            name = $(NF-1)
            printf "%-25s\n", name
        }
    '
}
