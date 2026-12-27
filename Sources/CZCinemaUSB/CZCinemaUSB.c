#include "CZCinemaUSB.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/usb/IOUSBLib.h>

static io_service_t find_device(const char *className, uint16_t vendor, uint16_t product) {
    CFMutableDictionaryRef matching = IOServiceMatching(className);
    if (!matching) return IO_OBJECT_NULL;
    SInt32 v = vendor, p = product;
    CFNumberRef vRef = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt32Type, &v);
    CFNumberRef pRef = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt32Type, &p);
    CFDictionarySetValue(matching, CFSTR("idVendor"), vRef);
    CFDictionarySetValue(matching, CFSTR("idProduct"), pRef);
    CFRelease(vRef);
    CFRelease(pRef);
    // Consumes `matching`. Port 0 is the default main port.
    return IOServiceGetMatchingService(0, matching);
}

int32_t zc_usb_control(uint16_t vendor, uint16_t product,
                       uint8_t requestType, uint8_t request,
                       uint16_t value, uint16_t index,
                       uint8_t *data, uint16_t length,
                       uint32_t *transferred) {
    if (transferred) *transferred = 0;

    io_service_t service = find_device("IOUSBHostDevice", vendor, product);
    if (!service) service = find_device("IOUSBDevice", vendor, product);
    if (!service) return kIOReturnNoDevice;

    IOCFPlugInInterface **plugin = NULL;
    SInt32 score = 0;
    IOReturn result = IOCreatePlugInInterfaceForService(service, kIOUSBDeviceUserClientTypeID,
                                                        kIOCFPlugInInterfaceID, &plugin, &score);
    IOObjectRelease(service);
    if (result != kIOReturnSuccess) return result;
    if (!plugin) return kIOReturnError;

    IOUSBDeviceInterface182 **device = NULL;
    HRESULT hr = (*plugin)->QueryInterface(plugin, CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID182), (LPVOID *)&device);
    IODestroyPlugInInterface(plugin);
    if (hr || !device) return kIOReturnError;

    IOUSBDevRequestTO req = {
        .bmRequestType = requestType,
        .bRequest = request,
        .wValue = value,
        .wIndex = index,
        .wLength = length,
        .pData = data,
        .wLenDone = 0,
        .noDataTimeout = 1000,
        .completionTimeout = 1000,
    };

    // The audio driver keeps using the device, so avoid opening it unless macOS insists.
    result = (*device)->DeviceRequestTO(device, &req);
    if (result == kIOReturnNotOpen) {
        IOReturn opened = (*device)->USBDeviceOpen(device);
        if (opened == kIOReturnSuccess) {
            result = (*device)->DeviceRequestTO(device, &req);
            (*device)->USBDeviceClose(device);
        } else {
            result = opened;
        }
    }
    if (transferred) *transferred = req.wLenDone;
    (*device)->Release(device);
    return result;
}
