#!/bin/bash

create_db(){
read -p "Enter Database name: " name
if [[ -z "$name" ]]
then echo "Name can't be empty"
elif ! is_valid_name "$name"
then echo "Invalid database name"
elif [[ -d "$DB/$name" ]]
then echo "Database already exists"
else 
mkdir "$DB/$name"
echo "Database Created Successfully"
fi
}

list_dbs(){
if [[ -z "$(ls "$DB")" ]]
then echo "No databases exist"
else 
echo "Existing Databases:"
ls "$DB"
fi
}
