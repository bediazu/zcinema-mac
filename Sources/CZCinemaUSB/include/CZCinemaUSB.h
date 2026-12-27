#ifndef CZCINEMAUSB_H
#define CZCINEMAUSB_H

#include <stdint.h>

/// Sends one USB control request to the first device that matches vendor/product.
/// Returns an IOReturn (0 = success, kIOReturnNoDevice if it is not connected).
/// `transferred` receives the number of bytes moved.
int32_t zc_usb_control(uint16_t vendor, uint16_t product,
                       uint8_t requestType, uint8_t request,
                       uint16_t value, uint16_t index,
                       uint8_t *data, uint16_t length,
                       uint32_t *transferred);

#endif
