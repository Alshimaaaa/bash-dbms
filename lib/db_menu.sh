#!/bin/bash

create_db(){
    read -r -p "Enter Database name: " name

    if [[ -z "$name" ]]
    then
        echo "Name can't be empty"

    elif ! is_valid_name "$name"
    then
        echo "Invalid database name"

    elif [[ -d "$DB/$name" ]]
    then
        echo "Database already exists"

    else
        mkdir "$DB/$name"
        echo "Database Created Successfully"
    fi
}


list_dbs(){
    if [[ -z "$(ls -A "$DB")" ]]
    then
        echo "No databases exist"

    else
        echo "Existing Databases:"
        ls -1 "$DB"
    fi
}


connect_db(){
    read -r -p "Enter Database name: " name

    if [[ -z "$name" ]]
    then
        echo "Name can't be empty"

    elif ! is_valid_name "$name"
    then
        echo "Invalid database name"

    elif [[ ! -d "$DB/$name" ]]
    then
        echo "Database doesn't exist"

    else
        CURRENT_DB="$DB/$name"

        echo "Connected to database: $name"

       table_menu
       CURRENT_DB=""
    fi
}


drop_db(){
    read -r -p "Enter Database name: " name

    if [[ -z "$name" ]]
    then
        echo "Name can't be empty"

    elif ! is_valid_name "$name"
    then
        echo "Invalid database name"

    elif [[ ! -d "$DB/$name" ]]
    then
        echo "Database doesn't exist"

    else
        read -r -p "Are you sure you want to drop $name? (y/n): " confirm

        if [[ "$confirm" == "y" || "$confirm" == "Y" ]]
        then
            rm -r -- "$DB/$name"

            echo "Database dropped successfully"

            if [[ "$CURRENT_DB" == "$DB/$name" ]]
            then
                CURRENT_DB=""
            fi

        else
            echo "Drop operation cancelled"
        fi
    fi
}
