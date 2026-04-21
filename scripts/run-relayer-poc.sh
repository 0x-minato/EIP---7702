#!/usr/bin/env bash
set -euo pipefail

RPC_URL="${RPC_URL:-http://127.0.0.1:8545}"

# Alice = authority EOA
ALICE="${ALICE:-0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266}"
ALICE_PK="${ALICE_PK:-0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80}"

# Relayer = transaction sender and gas payer
RELAYER="${RELAYER:-0x70997970C51812dc3A010C7d01b50e0d17dc79C8}"
RELAYER_PK="${RELAYER_PK:-0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d}"

echo "==> Checking RPC..."
cast chain-id --rpc-url "$RPC_URL" >/dev/null

echo "==> Creating Alice-signed 7702 auth for initialize()..."
AUTH_INIT="$(cast wallet sign-auth "$IMPL" --private-key "$ALICE_PK" --rpc-url "$RPC_URL")"

echo "==> Relayer initializes Alice delegated storage (Alice + relayer as guardians)..."
cast send "$ALICE" \
  "initialize(address[])" \
  "[$ALICE,$RELAYER]" \
  --auth "$AUTH_INIT" \
  --private-key "$RELAYER_PK" \
  --rpc-url "$RPC_URL" >/dev/null

echo "==> Preparing increment calldata..."
INCREMENT_DATA="$(cast calldata "increment()")"

echo "==> Creating fresh Alice-signed 7702 auth for executeGuardian()..."
AUTH_EXEC="$(cast wallet sign-auth "$IMPL" --private-key "$ALICE_PK" --rpc-url "$RPC_URL")"

echo "==> Relayer calls executeGuardian() through Alice delegated logic..."
cast send "$ALICE" \
  "executeGuardian((bytes,address,uint256)[])" \
  "[($INCREMENT_DATA,$COUNTER,0)]" \
  --auth "$AUTH_EXEC" \
  --private-key "$RELAYER_PK" \
  --rpc-url "$RPC_URL" >/dev/null

echo "==> Reading Counter.number..."
NUMBER="$(cast call "$COUNTER" "number()(uint256)" --rpc-url "$RPC_URL")"
echo "Counter.number = $NUMBER"

echo
echo "Relayer POC complete."
echo "Authority (Alice): $ALICE"
echo "Relayer:           $RELAYER"
echo "Implementation:    $IMPL"
echo "Counter:           $COUNTER"
