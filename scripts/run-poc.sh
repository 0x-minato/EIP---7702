#!/usr/bin/env bash
set -euo pipefail

RPC_URL="${RPC_URL:-http://127.0.0.1:8545}"
ALICE="${ALICE:-0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266}"
ALICE_PK="${ALICE_PK:-0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80}"

echo "==> Checking RPC..."
cast chain-id --rpc-url "$RPC_URL" >/dev/null

echo "==> Building contracts..."
forge build >/dev/null

echo "==> Deploying DelegateContractV2..."
DEPLOY_DELEGATE_OUT="$(forge create src/delegate.sol:DelegateContractV2 --private-key "$ALICE_PK" --rpc-url "$RPC_URL")"
IMPL="$(printf "%s\n" "$DEPLOY_DELEGATE_OUT" | awk '/Deployed to:/{print $3}')"
if [[ -z "${IMPL}" ]]; then
  echo "Failed to parse DelegateContractV2 deployment address"
  exit 1
fi
echo "Delegate implementation: $IMPL"

echo "==> Deploying Counter..."
DEPLOY_COUNTER_OUT="$(forge create src/Counter.sol:Counter --private-key "$ALICE_PK" --rpc-url "$RPC_URL")"
COUNTER="$(printf "%s\n" "$DEPLOY_COUNTER_OUT" | awk '/Deployed to:/{print $3}')"
if [[ -z "${COUNTER}" ]]; then
  echo "Failed to parse Counter deployment address"
  exit 1
fi
echo "Counter: $COUNTER"

echo "==> Initializing Alice delegated storage with Alice as guardian..."
cast send "$ALICE" \
  "initialize(address[])" \
  "[$ALICE]" \
  --auth "$IMPL" \
  --private-key "$ALICE_PK" \
  --rpc-url "$RPC_URL" >/dev/null

echo "==> Preparing increment calldata..."
INCREMENT_DATA="$(cast calldata "increment()")"

echo "==> Executing executeGuardian via Alice delegated logic..."
cast send "$ALICE" \
  "executeGuardian((bytes,address,uint256)[])" \
  "[($INCREMENT_DATA,$COUNTER,0)]" \
  --auth "$IMPL" \
  --private-key "$ALICE_PK" \
  --rpc-url "$RPC_URL" >/dev/null

echo "==> Reading Counter.number..."
NUMBER="$(cast call "$COUNTER" "number()(uint256)" --rpc-url "$RPC_URL")"
echo "Counter.number = $NUMBER"

echo
echo "POC complete."
echo "Authority (Alice): $ALICE"
echo "Implementation:     $IMPL"
echo "Counter:            $COUNTER"
