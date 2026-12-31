#include <Wire.h>
#include <Adafruit_PN532.h>
#include <avr/sleep.h>
#include <avr/power.h>

#define PN532_IRQ 6
#define PN532_RESET 5
#define BUTTON 4
#define LED 10
#define NFC_TIMEOUT_MS 500
#define HANDSHAKE_PASSCODE "cartridge"
#define HANDSHAKE_REPLY "yes"

Adafruit_PN532 nfc(PN532_IRQ, PN532_RESET);

String currentCommand = "";
String serialBuffer = "";

void blink(int repeat) {
  for (int i = 0; i < repeat; i++) {
    analogWrite(LED, 8);
    delay(120);
    analogWrite(LED, 0);
    delay(120);
  }
}

bool readTag(String &outText) {
  uint8_t uid[7];
  uint8_t uidLength;

  if (!nfc.readPassiveTargetID(PN532_MIFARE_ISO14443A, uid, &uidLength, NFC_TIMEOUT_MS))
    return false;

  uint8_t data[128];
  int index = 0;

  for (uint8_t page = 4; page < 40; page++) {
    uint8_t buf[4];

    if (!nfc.mifareultralight_ReadPage(page, buf))
      break;

    for (int i = 0; i < 4; i++) {
      data[index++] = buf[i];
    }

    if (page % 4 == 0)
      delay(1);
  }

  int i = 0;
  while (i < index && data[i] != 0x03) i++;
  if (i >= index) return true;

  i++;
  i++;
  i++;
  uint8_t typeLen = data[i++];
  uint8_t payloadLen = data[i++];

  i += typeLen;

  uint8_t langLen = data[i++];
  i += langLen;

  int textLen = payloadLen - 1 - langLen;
  if (textLen <= 0) return true;

  String result = "";

  for (int j = 0; j < textLen && i < index; j++) {
    result += (char)data[i++];
  }

  outText = result;
  return true;
}

void handleSerial() {
  while (Serial.available() > 0) {
    char c = (char)Serial.read();
    if (c == '\n' || c == '\r') {
      if (serialBuffer.length() > 0) {
        serialBuffer.trim();
        if (serialBuffer == HANDSHAKE_PASSCODE) {
          Serial.println(HANDSHAKE_REPLY);
        }
        serialBuffer = "";
      }
    } else if (serialBuffer.length() < 64) {
      serialBuffer += c;
    } else {
      // Avoid unbounded growth on unexpected input.
      serialBuffer = "";
    }
  }
}

void enterIdleSleep() {
  // SLEEP_MODE_IDLE halts the CPU but keeps timers/USB active, so the
  // serial connection to the host stays alive. The CPU wakes on the next
  // interrupt (e.g. timer0/millis tick or USB activity) then we re-check.
  set_sleep_mode(SLEEP_MODE_IDLE);
  sleep_enable();
  sleep_cpu();
  sleep_disable();
}

void setup() {
  pinMode(BUTTON, INPUT_PULLUP);
  pinMode(LED, OUTPUT);

  // Reduce unnecessary power/heat: disable ADC (not used).
  ADCSRA &= ~(1 << ADEN);
  power_adc_disable();

  Serial.begin(115200);
  delay(2000);

  blink(3);
  analogWrite(LED, 0);
  nfc.begin();

  if (!nfc.getFirmwareVersion()) {
    while (1) {
      // Halt instead of busy-spinning if the NFC module is missing.
      // Still respond to handshake so the daemon can detect us.
      handleSerial();
      enterIdleSleep();
    }
  }

  nfc.SAMConfig();
}

void loop() {
  // Respond to PC handshake requests ("cartridge" -> "yes").
  handleSerial();

  if (digitalRead(BUTTON) == LOW) {

    String payload;
    if (readTag(payload))
      currentCommand = payload;
    else
      currentCommand = "";

    if (currentCommand.length() > 0) {
      blink(2);
      Serial.println(currentCommand);
    } else {
      blink(1);
    }

    while (digitalRead(BUTTON) == LOW) {
      handleSerial();
      delay(20);
    }

    // Simple debounce after release.
    delay(50);
  } else {
    // Low-activity mode: park the CPU between checks.
    enterIdleSleep();
  }
}
