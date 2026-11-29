#ifndef QNN_AXI_H
#define QNN_AXI_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/*****************************************************************************
 * Base Address & Memory Parameters
 *****************************************************************************/
#define QNN_AXI_BASE_ADDR        0x43C00000U
#define QNN_INPUT_SIZE           784U
#define QNN_NUM_CLASSES          10U
#define QNN_MAGIC_ID             0x514E4E31U /* "QNN1" */

/*****************************************************************************
 * Register Offsets
 *****************************************************************************/
#define QNN_REG_CONTROL_OFFSET   0x0000U
#define QNN_REG_STATUS_OFFSET    0x0004U
#define QNN_REG_PRED_OFFSET      0x0008U
#define QNN_REG_ID_OFFSET        0x000CU
#define QNN_INPUT_BUFFER_OFFSET  0x0400U

/*****************************************************************************
 * Bit Masks and Flags
 *****************************************************************************/
#define QNN_CTRL_START_MASK      0x00000001U
#define QNN_CTRL_RESET_MASK      0x00000002U

#define QNN_STATUS_BUSY_MASK     0x00000001U
#define QNN_STATUS_DONE_MASK     0x00000002U

#define QNN_PRED_CLASS_MASK      0x0000000FU

/*****************************************************************************
 * Register Access Macros (Direct Memory-Mapped I/O)
 *****************************************************************************/
#define QNN_WRITE_REG(base, offset, val) \
    (*(volatile uint32_t *)((uintptr_t)(base) + (uintptr_t)(offset)) = (uint32_t)(val))

#define QNN_READ_REG(base, offset) \
    (*(volatile uint32_t *)((uintptr_t)(base) + (uintptr_t)(offset)))

/*****************************************************************************
 * Inline Helper Functions
 *****************************************************************************/

/**
 * @brief Reads the accelerator identification signature.
 * @return 32-bit hardware signature (should equal QNN_MAGIC_ID: 0x514E4E31).
 */
static inline uint32_t Qnn_ReadId(uintptr_t baseAddr) {
    return QNN_READ_REG(baseAddr, QNN_REG_ID_OFFSET);
}

/**
 * @brief Checks if the QNN accelerator signature matches expected magic word.
 * @return 1 if valid hardware present, 0 otherwise.
 */
static inline int Qnn_VerifyHardware(uintptr_t baseAddr) {
    return (Qnn_ReadId(baseAddr) == QNN_MAGIC_ID) ? 1 : 0;
}

/**
 * @brief Reads the status register.
 * @return Raw 32-bit status value.
 */
static inline uint32_t Qnn_ReadStatus(uintptr_t baseAddr) {
    return QNN_READ_REG(baseAddr, QNN_REG_STATUS_OFFSET);
}

/**
 * @brief Checks if the accelerator is currently computing.
 * @return 1 if busy, 0 if idle.
 */
static inline int Qnn_IsBusy(uintptr_t baseAddr) {
    return (QNN_READ_REG(baseAddr, QNN_REG_STATUS_OFFSET) & QNN_STATUS_BUSY_MASK) ? 1 : 0;
}

/**
 * @brief Checks if the sticky done flag is set.
 * @return 1 if inference completed, 0 otherwise.
 */
static inline int Qnn_IsDone(uintptr_t baseAddr) {
    return (QNN_READ_REG(baseAddr, QNN_REG_STATUS_OFFSET) & QNN_STATUS_DONE_MASK) ? 1 : 0;
}

/**
 * @brief Pulses the START bit to trigger inference.
 */
static inline void Qnn_Start(uintptr_t baseAddr) {
    QNN_WRITE_REG(baseAddr, QNN_REG_CONTROL_OFFSET, QNN_CTRL_START_MASK);
}

/**
 * @brief Applies soft reset to the accelerator pipeline.
 */
static inline void Qnn_SoftReset(uintptr_t baseAddr) {
    QNN_WRITE_REG(baseAddr, QNN_REG_CONTROL_OFFSET, QNN_CTRL_RESET_MASK);
}

/**
 * @brief Reads the final prediction (0-9).
 * @return Predicted MNIST class digit (0-9).
 */
static inline uint8_t Qnn_ReadPrediction(uintptr_t baseAddr) {
    return (uint8_t)(QNN_READ_REG(baseAddr, QNN_REG_PRED_OFFSET) & QNN_PRED_CLASS_MASK);
}

/**
 * @brief Writes a single INT8 pixel into the PL input buffer at specified index.
 * @param baseAddr AXI base address.
 * @param index Pixel index (0 to 783).
 * @param pixel Signed 8-bit quantized pixel value.
 */
static inline void Qnn_WritePixel(uintptr_t baseAddr, uint32_t index, int8_t pixel) {
    if (index < QNN_INPUT_SIZE) {
        uint32_t offset = QNN_INPUT_BUFFER_OFFSET + (index * 4U);
        QNN_WRITE_REG(baseAddr, offset, (uint32_t)(uint8_t)pixel);
    }
}

/**
 * @brief Transfers an entire 784-byte INT8 input vector to the accelerator.
 * @param baseAddr AXI base address.
 * @param input_vector Pointer to array of 784 signed INT8 bytes.
 */
static inline void Qnn_LoadInputVector(uintptr_t baseAddr, const int8_t *input_vector) {
    for (uint32_t i = 0; i < QNN_INPUT_SIZE; i++) {
        uint32_t offset = QNN_INPUT_BUFFER_OFFSET + (i * 4U);
        QNN_WRITE_REG(baseAddr, offset, (uint32_t)(uint8_t)input_vector[i]);
    }
}

#ifdef __cplusplus
}
#endif

#endif /* QNN_AXI_H */
