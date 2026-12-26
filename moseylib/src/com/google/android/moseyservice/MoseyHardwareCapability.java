package com.google.android.moseyservice;

import android.os.Parcel;
import android.os.Parcelable;

/** Structured AIDL parcelable: a size header, then the fields. */
public class MoseyHardwareCapability implements Parcelable {
    public byte[] moseyHardwareCapability;

    public static final Creator<MoseyHardwareCapability> CREATOR = new Creator<>() {
        @Override
        public MoseyHardwareCapability createFromParcel(Parcel in) {
            MoseyHardwareCapability capability = new MoseyHardwareCapability();
            capability.readFromParcel(in);
            return capability;
        }

        @Override
        public MoseyHardwareCapability[] newArray(int size) {
            return new MoseyHardwareCapability[size];
        }
    };

    /** Parcelable.PARCELABLE_STABILITY_VINTF; overrides a hidden method. */
    public final int getStability() {
        return 1;
    }

    @Override
    public int describeContents() {
        return 0;
    }

    @Override
    public final void writeToParcel(Parcel out, int flags) {
        int start = out.dataPosition();
        out.writeInt(0);
        out.writeByteArray(moseyHardwareCapability);
        int end = out.dataPosition();
        out.setDataPosition(start);
        out.writeInt(end - start);
        out.setDataPosition(end);
    }

    public final void readFromParcel(Parcel in) {
        int start = in.dataPosition();
        int size = in.readInt();
        if (size < 4 || size > in.dataSize() - start) {
            throw new IllegalArgumentException("Bad parcelable size " + size);
        }
        if (size > 4) {
            moseyHardwareCapability = in.createByteArray();
        }
        in.setDataPosition(start + size);
    }
}
