package com.google.android.moseylib;

import android.os.IBinder;
import android.os.Parcel;
import android.os.RemoteException;
import android.os.ServiceManager;

import com.google.android.moseyservice.MoseyHardwareCapability;

import java.util.function.Consumer;

/**
 * Client of the ROM's IMoseyService (version 3), with the API that Quick Share Extension
 * expects from the com.google.android.moseylib shared library.
 */
public class MoseyManager {
    private static final int LIBRARY_VERSION = 10;
    private static final String DESCRIPTOR = "com.google.android.moseyservice.IMoseyService";

    private static final int TRANSACTION_START = IBinder.FIRST_CALL_TRANSACTION;
    private static final int TRANSACTION_STOP = IBinder.FIRST_CALL_TRANSACTION + 1;
    private static final int TRANSACTION_UPDATE = IBinder.FIRST_CALL_TRANSACTION + 2;
    private static final int TRANSACTION_QUERY_CAPABILITY = IBinder.FIRST_CALL_TRANSACTION + 3;
    private static final int TRANSACTION_GET_VERSION = IBinder.LAST_CALL_TRANSACTION;

    private final IBinder service;

    public MoseyManager() {
        service = ServiceManager.waitForDeclaredService(DESCRIPTOR + "/default");
        if (service == null) {
            throw new IllegalStateException("Cannot get " + DESCRIPTOR + "/default");
        }
    }

    public int getVersion() {
        return LIBRARY_VERSION;
    }

    public int getServiceVersion() {
        Parcel reply = call(TRANSACTION_GET_VERSION, null);
        try {
            return reply.readInt();
        } finally {
            reply.recycle();
        }
    }

    public void start(int[] channels, IBinder binder, int maxSyntheticMdnsResponses, byte[] config) {
        call(TRANSACTION_START, out -> {
            out.writeIntArray(channels);
            out.writeStrongBinder(binder);
            out.writeInt(maxSyntheticMdnsResponses);
            out.writeByteArray(config);
        }).recycle();
    }

    public void stop() {
        call(TRANSACTION_STOP, out -> { }).recycle();
    }

    public void update(String countryCode, byte[] config) {
        call(TRANSACTION_UPDATE, out -> {
            out.writeString(countryCode);
            out.writeByteArray(config);
        }).recycle();
    }

    public MoseyHardwareCapability queryMoseyHardwareCapability() {
        Parcel reply = call(TRANSACTION_QUERY_CAPABILITY, null);
        try {
            return reply.readTypedObject(MoseyHardwareCapability.CREATOR);
        } finally {
            reply.recycle();
        }
    }

    /** Each method takes at most one structured parcelable: non-null marker, size, fields. */
    private Parcel call(int code, Consumer<Parcel> fields) {
        Parcel data = Parcel.obtain();
        Parcel reply = Parcel.obtain();
        boolean done = false;
        try {
            data.writeInterfaceToken(DESCRIPTOR);
            if (fields != null) {
                data.writeInt(1);
                int start = data.dataPosition();
                data.writeInt(0);
                fields.accept(data);
                int end = data.dataPosition();
                data.setDataPosition(start);
                data.writeInt(end - start);
                data.setDataPosition(end);
            }
            if (!service.transact(code, data, reply, 0)) {
                throw new RemoteException("Unimplemented");
            }
            reply.readException();
            done = true;
            return reply;
        } catch (RemoteException e) {
            throw new RuntimeException(e);
        } finally {
            data.recycle();
            if (!done) {
                reply.recycle();
            }
        }
    }
}
