#!/bin/bash
DB="$HOME/bash-dbms/databases"
mkdir -p "$DB"

is_valid_name(){
# add if empty here
if [[ $1 =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]] # add reserved words, max length ??
then return 0
else return 1
fi
}
