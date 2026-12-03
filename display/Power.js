.pragma library

var pending = {}
var holder = null

function acquire(owner) {
  if (holder && holder !== owner) return false
  holder = owner
  return true
}

function release(owner) {
  if (holder === owner) holder = null
}

function turnedOff() {
  return Object.assign({}, pending)
}

function setTurnedOff(off) {
  pending = Object.assign({}, off)
}
