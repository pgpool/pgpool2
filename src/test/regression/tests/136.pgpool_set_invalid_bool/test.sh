#!/usr/bin/env bash
#-------------------------------------------------------------------
# Test script for PGPOOL SET with boolean parameters.
#
# PGPOOL SET used to accept any value for a boolean parameter.
# eval_logical() returned -1 for an invalid value, the result was
# stored in a bool, and the parameter silently became "on".  Make
# sure that invalid values are rejected with an error and the
# current value is kept, and that valid spellings still work.
# 
# Discussion: https://github.com/pgpool/pgpool2/issues/189
#
source $TESTLIBS
TESTDIR=testdir
PSQL=$PGBIN/psql
export PGDATABASE=test

rm -fr $TESTDIR
mkdir $TESTDIR
cd $TESTDIR

# One backend node is enough.
echo -n "creating test environment..."
$PGPOOL_SETUP -m s -n 1 || exit 1
echo "done."

source ./bashrc.ports
export PGPORT=$PGPOOL_PORT
./startall
wait_for_pgpool_startup

# PGPOOL SET is session-local, so run everything in one psql session.
$PSQL -X -q -tA -v ON_ERROR_STOP=0 > results.txt 2>&1 <<'SQL'
PGPOOL SET log_statement = off;
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = maybe;
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = 85;
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = '';
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = on;
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = 'nonsense';
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = 'o';
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = 'FALSE';
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = 'y';
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = 0;
PGPOOL SHOW log_statement;
PGPOOL SET log_statement = 1;
PGPOOL SHOW log_statement;
SQL

./shutdownall

# Drop psql's "<stdin>:N:" prefix so line numbers don't matter.
sed -e 's/^psql:<stdin>:[0-9]*: //' results.txt > results_tmp

cat > expected.txt <<'EXP'
off
ERROR:  parameter "log_statement" requires a Boolean value
off
ERROR:  parameter "log_statement" requires a Boolean value
off
ERROR:  parameter "log_statement" requires a Boolean value
off
on
ERROR:  parameter "log_statement" requires a Boolean value
on
ERROR:  parameter "log_statement" requires a Boolean value
on
off
on
off
on
EXP

diff expected.txt results_tmp
if [ $? != 0 ]; then
    echo "PGPOOL SET boolean validation test failed"
    exit 1
fi
exit 0
